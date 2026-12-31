// Run the web test platform explicitly. On Windows Flutter 3.41.x checks
// a backslash path against "canvaskit/", then falls back to serving test/.
import {spawn} from 'node:child_process';
import {once} from 'node:events';
import {constants,copyFileSync,mkdirSync,readFileSync,rmdirSync,unlinkSync} from 'node:fs';
import {join,resolve} from 'node:path';
import {fileURLToPath,pathToFileURL} from 'node:url';

const root = fileURLToPath(new URL('../',import.meta.url));
const windows = process.platform === 'win32';

function stageRenderer() {
  if (!windows) return () => {};
  const config = join(root,'.dart_tool','package_config.json');
  const flutter = JSON.parse(readFileSync(config,'utf8')).packages.find(p => p.name === 'flutter');
  const sdk = resolve(fileURLToPath(new URL(flutter.rootUri,pathToFileURL(config))),'../..');
  const source = join(sdk,'bin','cache','flutter_web_sdk','canvaskit');
  const target = join(root,'test','canvaskit');
  const cleanup = [];
  function dispose() {
    for (const action of cleanup.reverse()) action();
  }
  try {
    // Refuse pre-existing files or links. Never delete an existing test tree.
    for (const name of ['', 'chromium']) {
      const dir = join(target,name);
      mkdirSync(dir);
      cleanup.push(()=>rmdirSync(dir));
      for (const file of ['canvaskit.js','canvaskit.wasm']) {
        const out = join(dir,file);
        copyFileSync(join(source,name,file),out,constants.COPYFILE_EXCL);
        cleanup.push(()=>unlinkSync(out));
      }
    }
    return dispose;
  } catch (error) {
    dispose();
    throw error;
  }
}

export async function runChrome() {
  const cleanup = stageRenderer();
  try {
    const args = ['test','--platform','chrome','--no-pub','--reporter','expanded',
      'test/after_sales_test.dart','test/order_cancellation_test.dart'];
    const child = spawn(windows?'cmd.exe':'flutter',windows?['/d','/c','flutter.bat',...args]:args,
      {cwd:root,windowsHide:true,stdio:'inherit',env:{...process.env,FLUTTER_SUPPRESS_ANALYTICS:'true'}});
    const [code] = await once(child,'exit');
    if (code !== 0) throw new Error('Flutter Chrome test failed');
  } finally {
    cleanup();
  }
}
if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  await runChrome();
}
