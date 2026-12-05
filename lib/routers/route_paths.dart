String projectLocation(String projectId) =>
    '/projects/${Uri.encodeComponent(projectId)}';

String authLocation(String path, String? destination) => Uri(
  path: path,
  queryParameters: destination == null ? null : {'from': destination},
).toString();

String? authDestination(Uri uri) {
  final from = uri.queryParameters['from'];
  if (from == null || !from.startsWith('/') || from.startsWith('//')) {
    return null;
  }
  final target = Uri.tryParse(from);
  if (target == null || target.hasAuthority || target.hasScheme) return null;
  if (const {
    '/',
    '/loading',
    '/signin',
    '/signup',
    '/forgotPassword',
  }.contains(target.path)) {
    return null;
  }
  return target.toString();
}
