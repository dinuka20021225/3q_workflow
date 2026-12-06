// Run against the local Firestore emulator on port 8787, with firestore.rules loaded.
const assert = require('node:assert/strict');

const project = 'demo-workflow-privileges';
const root = `projects/${project}/databases/(default)/documents`;
const base = `http://127.0.0.1:8787/v1/${root}`;

function token(uid) {
  const encode = (value) => Buffer.from(JSON.stringify(value)).toString('base64url');
  const now = Math.floor(Date.now() / 1000);
  return `${encode({ alg: 'none', typ: 'JWT' })}.${encode({
    iss: `https://securetoken.google.com/${project}`, aud: project,
    sub: uid, user_id: uid, iat: now, exp: now + 3600,
    email: `${uid}@example.test`, firebase: { sign_in_provider: 'password' },
  })}.`;
}

function field(value) {
  if (value instanceof Date) return { timestampValue: value.toISOString() };
  if (Array.isArray(value)) return { arrayValue: { values: value.map(field) } };
  return value === null ? { nullValue: null } : typeof value === 'boolean'
    ? { booleanValue: value } : { stringValue: value };
}
function write(path, data, mask) {
  const fields = Object.fromEntries(Object.entries(data).map(([key, value]) => [key, field(value)]));
  return {
    update: { name: `${root}/${path}`, fields },
    ...(mask ? { updateMask: { fieldPaths: Object.keys(data) } } : {}),
  };
}
const remove = (path) => ({ delete: `${root}/${path}` });

async function request(label, expected, uid, path, body) {
  const headers = { 'Content-Type': 'application/json' };
  if (uid) headers.Authorization = `Bearer ${uid === 'seed' ? 'owner' : token(uid)}`;
  const response = await fetch(base + path, {
    headers, method: body ? 'POST' : 'GET', body: body ? JSON.stringify(body) : undefined,
  });
  assert.equal(response.status, expected, `${label}: ${await response.text()}`);
}
const commit = (label, expected, uid, ...writes) =>
  request(label, expected, uid, ':commit', { writes });
const get = (label, expected, uid, path) =>
  request(label, expected, uid, '/' + path);
const query = (label, expected, uid, collectionId, where, allDescendants = false) =>
  request(label, expected, uid, ':runQuery', { structuredQuery: {
    from: [{ collectionId, allDescendants }], ...(where ? { where } : {}),
  } });
const eq = (fieldPath, value) => ({ fieldFilter: { field: { fieldPath }, op: 'EQUAL', value: field(value) } });
const profile = (uid, departmentId = null) => write(`users/${uid}`, {
  name: uid, email: `${uid}@example.test`, departmentId, isAdmin: false,
});
const assigned = (uid, departmentId) => [
  write(`memberships/${uid}`, { departmentId }),
  write(`users/${uid}`, { departmentId }, true),
];

(async () => {
  const cleanup = await fetch(
    'http://127.0.0.1:8787/emulator/v1/projects/demo-workflow-privileges/databases/(default)/documents',
    { method: 'DELETE' },
  );
  assert.ok(cleanup.ok, 'Could not initialize the isolated emulator database');
  await commit('seed role matrix', 200, 'seed',
    write('workspace/ownership', { ownerUid: 'boss' }),
    write('departments/alpha', { name: 'Alpha', headUid: 'lead', archived: false }),
    write('departments/beta', { name: 'Beta', headUid: null, archived: false }),
    profile('boss'), profile('lead', 'alpha'), profile('member', 'alpha'),
    profile('other', 'beta'), profile('pending'), profile('newhire'), profile('recruit'),
    write('memberships/lead', { departmentId: 'alpha' }),
    write('memberships/member', { departmentId: 'alpha' }),
    write('memberships/other', { departmentId: 'beta' }),
    write('userDirectory/lead', { name: 'lead' }),
    write('projects/alpha-p', { departmentId: 'alpha', createdById: 'lead' }),
    write('projects/beta-p', { departmentId: 'beta', createdById: 'boss' }),
    write('projects/alpha-p/tasks/t', { departmentId: 'alpha', assignedUserId: 'member', status: 'Not Started' }),
  );
  for (const uid of ['boss', 'lead', 'member', 'pending']) {
    await commit(`${uid} cannot recreate retired daily checklists`, 403, uid,
      write('dailyWork/20261205/entries/' + uid, {items: ['Retired'], done: [], submitted: false, departmentId: 'alpha'}));
  }
  await get('anonymous cannot get directory', 403, null, 'userDirectory/lead');
  await get('pending can read directory', 200, 'pending', 'userDirectory/lead');
  await get('pending cannot get private employee profile', 403, 'pending', 'users/member');
  await get('member can get same-department project', 200, 'member', 'projects/alpha-p');
  await get('member cannot get cross-department project', 403, 'member', 'projects/beta-p');
  await query('head lists pending profiles', 200, 'lead', 'users',
    { unaryFilter: { field: { fieldPath: 'departmentId' }, op: 'IS_NULL' } });
  await query('member cannot list pending profiles', 403, 'member', 'users',
    { unaryFilter: { field: { fieldPath: 'departmentId' }, op: 'IS_NULL' } });
  await query('member can query own department projects', 200, 'member', 'projects', eq('departmentId', 'alpha'));
  const projectTasks = (label, expected, uid, id) =>
    request(label, expected, uid, '/projects/' + id + ':runQuery', {
      structuredQuery: {from: [{collectionId: 'tasks'}]},
    });
  await projectTasks('head can list sibling tasks to recompute project status', 200, 'lead', 'alpha-p');
  await projectTasks('head cannot list tasks from another department project', 403, 'lead', 'beta-p');
  await projectTasks('pending user cannot list project tasks', 403, 'pending', 'alpha-p');
  await query('member can query own department task group', 200, 'member', 'tasks', eq('departmentId', 'alpha'), true);
  await query('member cannot query another department task group', 403, 'member', 'tasks', eq('departmentId', 'beta'), true);
  await get('head transaction may read absent pending membership', 404, 'lead', 'memberships/recruit');
  await commit('head cannot create department', 403, 'lead',
    write('departments/other', { name: 'Other', headUid: null, archived: false }));
  await commit('owner can create department', 200, 'boss',
    write('departments/other', { name: 'Other', headUid: null, archived: false }));
  await commit('pending cannot self-assign', 403, 'pending', ...assigned('pending', 'alpha'));
  await commit('head cannot assign outside own department', 403, 'lead', ...assigned('recruit', 'beta'));
  await commit('head cannot assign by writing membership alone', 403, 'lead',
    write('memberships/recruit', { departmentId: 'alpha' }));
  await commit('head can add a pending employee', 200, 'lead', ...assigned('recruit', 'alpha'));
  await commit('head cannot appoint another head', 403, 'lead',
    write('departments/alpha', { headUid: 'recruit' }, true));
  await commit('member cannot create project', 403, 'member',
    write('projects/member-project', { departmentId: 'alpha', createdById: 'member' }));
  for (const uid of ['boss', 'lead', 'member']) {
    await commit(`${uid} can create a personal note`, 200, uid,
      write(`notes/${uid}-note`, {createdById: uid, title: 'Private note'}));
    await get(`${uid} can read own note`, 200, uid, `notes/${uid}-note`);
  }
  await commit('unassigned cannot create notes', 403, 'pending',
    write('notes/pending-note', {createdById: 'pending', title: 'Private note'}));
  await get('head cannot read member private notes', 403, 'lead', 'notes/member-note');
  await get('member cannot read head private notes', 403, 'member', 'notes/lead-note');
  await get('owner can review member notes', 200, 'boss', 'notes/member-note');
  await commit('member cannot move a note to another author', 403, 'member',
    write('notes/member-note', {createdById: 'lead'}, true));
  await commit('head can create project in own department', 200, 'lead',
    write('projects/head-project', { departmentId: 'alpha', createdById: 'lead' }));
  await commit('head cannot create project in another department', 403, 'lead',
    write('projects/head-other', { departmentId: 'beta', createdById: 'lead' }));
  await commit('member can change own task status', 200, 'member',
    write('projects/alpha-p/tasks/t', { status: 'Ongoing' }, true));
  await commit('member cannot set an invalid status', 403, 'member',
    write('projects/alpha-p/tasks/t', { status: 'Unknown' }, true));
  await commit('other employee cannot change task status', 403, 'recruit',
    write('projects/alpha-p/tasks/t', { status: 'Completed' }, true));
  await commit('head cannot assign task across departments', 403, 'lead',
    write('projects/alpha-p/tasks/t', { assignedUserId: 'other' }, true));
  await commit('owner can appoint a pending employee as head atomically', 200, 'boss',
    ...assigned('newhire', 'beta'), write('departments/beta', { headUid: 'newhire' }, true));
  await commit('owner cannot move a head without clearing the old role', 403, 'boss',
    ...assigned('newhire', 'alpha'));
  await commit('owner can clear old head role and move employee together', 200, 'boss',
    ...assigned('newhire', 'alpha'), write('departments/beta', { headUid: null }, true));
  await commit('former head no longer has head capabilities', 403, 'newhire',
    write('projects/former-head', { departmentId: 'alpha', createdById: 'newhire' }));
  // Timer timestamps are server-authored and a lock cannot be replaced without
  // closing the old session in the same atomic operation.
  const stamp = (path, data, timestamps, mask = true) => ({
    ...write(path, data, mask),
    updateTransforms: timestamps.map(fieldPath => ({fieldPath, setToServerValue: 'REQUEST_TIME'})),
  });
  const timedPath = id => `projects/alpha-p/tasks/${id}`;
  const sessionPath = id => `taskTimeEntries/${id}`;
  const timerPath = 'taskTimers/member';
  const startTime = (taskId, sessionId, first = true) => [
    stamp(sessionPath(sessionId), {projectId: 'alpha-p', taskId, employeeId: 'member',
      departmentId: 'alpha', endedAt: null}, ['startedAt'], false),
    write(timerPath, {projectId: 'alpha-p', taskId, departmentId: 'alpha', sessionId}),
    stamp(timedPath(taskId), {status: 'Ongoing', activeSessionId: sessionId,
      activeTimerUserId: 'member', timeTrackingStarted: true}, first ? ['actualStartDate', 'lastUpdated'] : ['lastUpdated']),
  ];
  const closeTime = (taskId, sessionId, status = 'Ongoing') => [
    stamp(sessionPath(sessionId), {}, ['endedAt']),
    write(timedPath(taskId), {activeSessionId: null, activeTimerUserId: null, status}, true),
  ];
  await commit('seed a second assigned task', 200, 'seed',
    write(timedPath('t2'), {departmentId: 'alpha', assignedUserId: 'member', status: 'Not Started'}));
  await commit('cannot create an orphan time entry', 403, 'member',
    stamp(sessionPath('orphan'), {projectId: 'alpha-p', taskId: 't', employeeId: 'member',
      departmentId: 'alpha', endedAt: null}, ['startedAt'], false));
  await commit('cannot forge an old start timestamp', 403, 'member',
    write(sessionPath('forged'), {projectId: 'alpha-p', taskId: 't', employeeId: 'member',
      departmentId: 'alpha', startedAt: new Date('2020-01-01T00:00:00Z'), endedAt: null}),
    write(timerPath, {projectId: 'alpha-p', taskId: 't', departmentId: 'alpha', sessionId: 'forged'}),
    stamp(timedPath('t'), {status: 'Ongoing', activeSessionId: 'forged', activeTimerUserId: 'member', timeTrackingStarted: true}, ['actualStartDate']));
  await commit('employee starts own timer atomically', 200, 'member', ...startTime('t', 'session-1'));
  await commit('cannot start a second timer without closing the first', 403, 'member', ...startTime('t2', 'session-2'));
  await commit('switching tasks closes the first timer atomically', 200, 'member',
    ...closeTime('t', 'session-1'), ...startTime('t2', 'session-2'));
  await commit('cannot end a session while leaving it active', 403, 'member', stamp(sessionPath('session-2'), {}, ['endedAt']));
  await commit('cannot delete a task with an active timer', 403, 'lead', remove(timedPath('t2')));
  await commit('pause releases the timer and ends its session', 200, 'member', ...closeTime('t2', 'session-2'), remove(timerPath));
  await commit('resume preserves the original start timestamp', 200, 'member', ...startTime('t', 'session-3', false));
  await get('cross-department user cannot view time entry', 403, 'other', sessionPath('session-3'));
  await get('owner may review time entries', 200, 'boss', sessionPath('session-3'));
  await commit('employee cannot edit old recorded time', 403, 'member',
    write(sessionPath('session-1'), {startedAt: new Date('2020-01-01T00:00:00Z')}, true));
  await commit('head can stop an assigned employee timer', 200, 'lead', ...closeTime('t', 'session-3', 'Completed'), remove(timerPath));
  await commit('closed time entries cannot be deleted', 403, 'boss', remove(sessionPath('session-3')));
  for (const [uid, expected] of [['boss', 200], ['lead', 200], ['member', 200], ['other', 403], ['pending', 403]]) {
    await query(`${uid} time entries are department scoped`, expected, uid, 'taskTimeEntries', eq('departmentId', 'alpha'));
  }
  await commit('seed task assigned to department head', 200, 'seed',
    write(timedPath('head-task'), {departmentId: 'alpha', assignedUserId: 'lead', status: 'Not Started'}));
  const headStart = [
    stamp(sessionPath('head-session'), {projectId: 'alpha-p', taskId: 'head-task', employeeId: 'lead',
      departmentId: 'alpha', endedAt: null}, ['startedAt'], false),
    write('taskTimers/lead', {projectId: 'alpha-p', taskId: 'head-task', departmentId: 'alpha', sessionId: 'head-session'}),
    stamp(timedPath('head-task'), {status: 'Ongoing', activeSessionId: 'head-session', activeTimerUserId: 'lead',
      timeTrackingStarted: true}, ['actualStartDate', 'lastUpdated']),
  ];
  await commit('member cannot start the head timer', 403, 'member', ...headStart);
  await commit('head starts own assigned task', 200, 'lead', ...headStart);
  await commit('head completion closes timer atomically', 200, 'lead',
    ...closeTime('head-task', 'head-session', 'Completed'), remove('taskTimers/lead'));
  await commit('owner can unassign an employee atomically', 200, 'boss',
    remove('memberships/member'), write('users/member', { departmentId: null }, true));
  await get('unassigned employee loses former project access', 403, 'member', 'projects/alpha-p');
  await commit('unassigned employee loses former task write access', 403, 'member',
    write('projects/alpha-p/tasks/t', { status: 'Completed' }, true));
  await commit('head cannot assign the owner', 403, 'lead', ...assigned('boss', 'alpha'));
  await commit('owner can join a department', 200, 'boss', ...assigned('boss', 'alpha'));
  await get('owner keeps cross-department project access', 200, 'boss', 'projects/beta-p');
  await commit('owner can change their department', 200, 'boss', ...assigned('boss', 'beta'));
  await commit('owner can clear their department', 200, 'boss',
    remove('memberships/boss'), write('users/boss', { departmentId: null }, true));
  console.log('Firestore role and department access checks passed.');
})().catch((error) => { console.error(error.message); process.exitCode = 1; });
