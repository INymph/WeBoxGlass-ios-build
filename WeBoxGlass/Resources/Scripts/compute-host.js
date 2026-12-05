// Trusted parent page: request code runs only in the Worker, never in this bridge's realm.
(function () {
  'use strict';
  let worker = null, address = null, finished = false;
  function stop() {
    if (worker) { worker.terminate(); worker = null; }
    if (address) { URL.revokeObjectURL(address); address = null; }
  }
  window.__wbComputeStop = stop;
  window.__wbComputeStart = function (workerSource, raw, token) {
    if (worker || finished) throw Error('计算任务已经启动');
    function finish(reply) {
      if (finished) return;
      finished = true;
      stop();
      window.webkit.messageHandlers.wbxCompute.postMessage({token:token,reply:reply});
    }
    address = URL.createObjectURL(new Blob([workerSource], {type:'text/javascript'}));
    worker = new Worker(address);
    worker.onmessage = function (event) {
      const reply = event.data;
      if (typeof reply !== 'string' || reply.length > 1024 * 1024 || new TextEncoder().encode(reply).byteLength > 1024 * 1024) {
        finish(JSON.stringify({ok:false,error:'计算结果无效或超过 1 MiB'}));
      } else { finish(reply); }
    };
    worker.onerror = function (event) {
      event.preventDefault();
      finish(JSON.stringify({ok:false,error:String(event.message || '独立 Worker 启动失败').slice(0,512)}));
    };
    worker.onmessageerror = function () { finish(JSON.stringify({ok:false,error:'计算结果无法传递'})); };
    worker.postMessage(JSON.parse(raw));
    return 'started';
  };
})();
