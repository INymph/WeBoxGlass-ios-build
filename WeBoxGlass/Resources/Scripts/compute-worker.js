// iOS CPU-only adaptation of Android's per-call Worker contract. No app bridge is installed here.
(function () {
  'use strict';
  const send = self.postMessage.bind(self);
  const stringify = JSON.stringify.bind(JSON);
  const encode = new TextEncoder();
  const bytesFromBase64 = atob.bind(self);
  const Bytes = Uint8Array;
  const entries = Object.entries;
  const create = Object.create;
  const invoke = Function;
  const denied = function () { throw Error('计算环境不提供网络、存储或嵌套 Worker'); };
  for (const name of ['fetch','XMLHttpRequest','WebSocket','EventSource','WebTransport','Worker','SharedWorker','BroadcastChannel','importScripts','postMessage']) {
    try { Object.defineProperty(self, name, {value:denied,writable:false,configurable:false}); } catch (_) {}
  }
  for (const name of ['indexedDB','caches','localStorage','sessionStorage']) {
    try { Object.defineProperty(self, name, {value:undefined,writable:false,configurable:false}); } catch (_) {}
  }
  try { Object.defineProperty(navigator, 'storage', {value:undefined,writable:false,configurable:false}); } catch (_) {}
  self.onmessage = async function (event) {
    try {
      const request = event.data, binaries = create(null);
      for (const [name, value] of entries(request.binaries || {})) {
        const raw = bytesFromBase64(value), bytes = new Bytes(raw.length);
        for (let i = 0; i < raw.length; i++) bytes[i] = raw.charCodeAt(i);
        binaries[name] = bytes;
      }
      const fn = invoke('input', 'binaries', '"use strict";return (' + request.code + ')(input,binaries);');
      const value = await fn(request.input, binaries);
      const reply = stringify({ok:true,value:value === undefined ? null : value});
      if (reply.length > 1024 * 1024 || encode.encode(reply).byteLength > 1024 * 1024) throw Error('计算结果超过 1 MiB');
      send(reply);
    } catch (error) {
      send(stringify({ok:false,error:String(error && error.message || error).slice(0,512)}));
    }
  };
})();
