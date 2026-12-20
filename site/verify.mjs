// Only read a file of the expected size. Never send its contents or name.
export async function matchesRelease(file, size, expected) {
  if (file.size !== size) return false;
  const bytes = await crypto.subtle.digest('SHA-256', await file.arrayBuffer());
  const hash = Array.from(new Uint8Array(bytes), n => n.toString(16).padStart(2, '0')).join('');
  return hash === expected;
}
