import { spawnSync } from 'node:child_process';

const credentialPatterns = [
  'sb_secret_[[:alnum:]_-]{20,}',
  '(SB-)?Mid-server-[[:alnum:]_-]{16,}',
  'RAJAONGKIR_API_KEY=[[:alnum:]]{28,}([^[:alnum:]_]|$)',
  'SUPABASE_SERVICE_ROLE_KEY=eyJ[[:alnum:]_-]+[.][[:alnum:]_-]+[.][[:alnum:]_-]+',
  '-----BEGIN (RSA |EC |OPENSSH |DSA |ENCRYPTED )?PRIVATE KEY-----',
];

function gitPaths(args, allowNoMatches = false) {
  const result = spawnSync('git', args, { encoding: 'utf8' });
  if (allowNoMatches && result.status === 1) return [];
  if (result.status !== 0 || result.error) {
    throw new Error('Git could not read the index for the credential check.');
  }
  return result.stdout.split('\0').filter(Boolean);
}

try {
  const environmentFiles = gitPaths(['ls-files', '-z']).filter((path) => {
    const name = path.split('/').at(-1).toLowerCase();
    return /^\.env(?:\.|$)/.test(name) &&
      !['.env.example', '.env.sample', '.env.template'].includes(name);
  });
  const credentialFiles = gitPaths([
    'grep', '--cached', '-I', '-l', '-z', '-E',
    ...credentialPatterns.flatMap((pattern) => ['-e', pattern]), '--',
  ], true);
  const flagged = new Set([...environmentFiles, ...credentialFiles]);
  if (flagged.size > 0) {
    console.error('Potential credentials in the Git index. Review these files:');
    for (const path of flagged) console.error(`  ${JSON.stringify(path)}`);
    process.exitCode = 1;
  } else {
    console.log('Tracked credential check passed.');
  }
} catch (error) {
  console.error(error.message);
  process.exitCode = 1;
}
