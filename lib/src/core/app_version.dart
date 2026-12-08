/// Build-time application version shared by backup manifests and HTTP User-Agents.
const String kBandMoleAppVersion = String.fromEnvironment(
  'BANDMOLE_VERSION',
  defaultValue: '1.0.0',
);
