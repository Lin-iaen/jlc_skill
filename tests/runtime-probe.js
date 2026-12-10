const version = eda.sys_Environment.getEditorCurrentVersion();
const isClient = eda.sys_Environment.isClient();
const isHalfOfflineMode = eda.sys_Environment.isHalfOfflineMode();
if (!isClient || typeof version !== 'string' || version.length === 0) {
  throw new Error('Expected a desktop editor with a nonempty runtime version.');
}
return { version, isClient, isHalfOfflineMode };
