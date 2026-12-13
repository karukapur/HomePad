// Executed inside an ephemeral HomePad WebKit page. Only the bundled module
// and this bootstrap become worker code. User input travels as data.
function bootstrap() {
  self.onmessage = async ({data}) => {
    const buffer = new Uint8Array(8192);
    let n = 0;
    function write(bytes) {
      if (n < buffer.length) buffer.set(bytes.subarray(0, buffer.length - n), n);
      n += bytes.length;
    }
    let error = '';
    try {
      const bytes = Uint8Array.from(atob(data.binary), c => c.charCodeAt(0));
      const url = URL.createObjectURL(new Blob([bytes], {type:'application/wasm'}));
      const mp = await loadMicroPython({url, stdin:()=>null, stdout:write, stderr:write, linebuffer:false});
      mp.runPython('import json\nstatus = json.loads(' + JSON.stringify(data.snapshot) + ')');
      mp.runPython(data.source);
    } catch (e) {
      error = String(e).slice(0, 1024);
    }
    const output = new TextDecoder().decode(buffer.subarray(0,n)) + (n > buffer.length ? '\n[Output truncated]' : '');
    self.postMessage({state:error ? 'Failed' : 'Completed', output:output + error});
  };
}
const url = URL.createObjectURL(new Blob([moduleText,'\n',bootstrap.toString(),'\nbootstrap();'], {type:'text/javascript'}));
const worker = new Worker(url, {type:'module'});
try {
  return await new Promise(resolve => {
    worker.onmessage = e => resolve({state:e.data.state === 'Completed' ? 'Completed' : 'Failed',
      output:String(e.data.output).slice(0,9400)});
    worker.onerror = () => resolve({state:'Failed', output:'Could not load the Python worker.'});
    setTimeout(() => resolve({state:'Timed out', output:'Run exceeded 5 seconds.'}), 5000);
    worker.postMessage({source,snapshot,binary});
  });
} finally {
  worker.terminate();
  URL.revokeObjectURL(url);
}
