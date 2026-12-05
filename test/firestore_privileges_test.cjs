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
  const day = new Date(Date.now() + 330 * 60000).toISOString().slice(0, 10).replaceAll('-', '');
  const entry = (uid, date = day) => 'dailyWork/' + date + '/entries/' + uid;
  const plan = { departmentId: 'alpha', items: ['Draft', 'Review'], done: ['Draft'], submitted: false };
  await get('member can read their empty day', 404, 'member', entry('member'));
  await commit('member can save their own plan', 200, 'member', write(entry('member'), plan));
  await commit('owner cannot create a time chart', 403, 'boss', write(entry('boss'), {...plan, departmentId: null}));
  await commit('member cannot change another day', 403, 'member', write(entry('member', '20200101'), plan));
  await commit('completion must belong to plan', 403, 'member', write(entry('member'), {...plan, done: ['Unplanned']}));
  await commit('member cannot reuse a plan item', 403, 'member', write(entry('member'), {...plan, items: ['Draft', 'Draft']}));
  await commit('unassigned user cannot create a plan', 403, 'pending', write(entry('pending'), {...plan, departmentId: null}));
  await commit('head cannot change an employee checklist', 403, 'lead', write(entry('member'), plan));
  await get('head cannot view another employee draft', 403, 'lead', entry('member'));
  await get('peer cannot read another employee checklist', 403, 'other', entry('member'));
  await get('owner may view any checklist', 200, 'boss', entry('member'));
  await commit('other department can save its own plan', 200, 'other', write(entry('other'), {...plan, departmentId: 'beta'}));
  await get('head cannot view other department progress', 403, 'lead', entry('other'));
  const teamQuery = (expected, uid, where) => request('daily work team query', expected, uid, '/dailyWork/' + day + ':runQuery', {
    structuredQuery: {from: [{collectionId: 'entries'}], ...(where ? {where} : {})},
  });
  const submittedIn = department => ({compositeFilter: {
    op: 'AND', filters: [eq('departmentId', department), eq('submitted', true)],
  }});
  await teamQuery(200, 'lead', submittedIn('alpha'));
  await teamQuery(200, 'member', submittedIn('alpha'));
  await teamQuery(403, 'member', eq('departmentId', 'alpha'));
  await teamQuery(403, 'member', submittedIn('beta'));
  await teamQuery(403, 'lead');
  await teamQuery(403, 'other', eq('departmentId', 'beta'));
  await teamQuery(200, 'boss');
  await commit('member cannot change their plan while submitting', 403, 'member',
    write(entry('member'), {...plan, done: ['Draft', 'Review'], submitted: true}));
  await commit('member can submit their day', 200, 'member', write(entry('member'), {...plan, submitted: true}));
  await commit('submitted day is locked', 403, 'member', write(entry('member'), plan));
  await get('same department can read a submitted chart', 200, 'lead', entry('member'));
  await get('other departments cannot read a submitted chart', 403, 'other', entry('member'));
  await commit('employee cannot delete submitted chart', 403, 'member', remove(entry('member')));
  await commit('head cannot delete employee submitted chart', 403, 'lead', remove(entry('member')));
  await commit('owner can delete submitted chart', 200, 'boss', remove(entry('member')));
  await commit('owner cannot delete employee draft', 403, 'boss', remove(entry('other')));
  await commit('employee can delete own draft', 200, 'other', remove(entry('other')));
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
