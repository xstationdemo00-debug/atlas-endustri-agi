export function passwordResetRedirect(location) {
  return new URL('#/reset-password', `${location.origin}${location.pathname}`).href;
}

export function readPasswordResetCallback(href) {
  const url = new URL(href);
  // Neon Auth adds the callback parameters before the HashRouter fragment.
  const hasError = url.searchParams.has('error');
  if (!hasError && !url.searchParams.has('token')) return { token: null, cleanUrl: href };
  const token = hasError ? null : url.searchParams.get('token');
  url.searchParams.delete('token');
  url.searchParams.delete('error');
  return { token, cleanUrl: url.href };
}
