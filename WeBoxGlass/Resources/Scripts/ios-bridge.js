// The engine exposes only these three C callbacks. No filesystem or OS JS modules.
(function () {
  let sequence = 0;
  const pending = new Map();
  const nativeSync = function (request) {
    const reply = JSON.parse(__hostSync(request));
    if (!reply.ok) throw new Error(reply.error || '宿主接口失败');
    return JSON.stringify(reply.value === undefined ? null : reply.value);
  };
  globalThis.__nativeSync = nativeSync;
  globalThis.__nativeAsync = function (request) {
    if (pending.size >= 16) return Promise.reject(new Error('并行请求超过 16 个'));
    const identifier = ++sequence;
    return new Promise((resolve, reject) => {
      pending.set(identifier, { resolve, reject });
      try { __hostStartAsync(identifier, request); }
      catch (error) { pending.delete(identifier); reject(error); }
    });
  };
  globalThis.__hostResolveAsync = function (identifier, success, raw) {
    const waiter = pending.get(identifier);
    if (!waiter) return;
    pending.delete(identifier);
    try {
      const value = JSON.parse(raw);
      if (success) waiter.resolve(value);
      else waiter.reject(new Error(String(value)));
    } catch (error) { waiter.reject(error); }
  };
  globalThis.__hostBegin = function (identifier, name, argumentsJSON) {
    Promise.resolve().then(() => __weboxInvoke(name, argumentsJSON))
      .then(value => __hostComplete(identifier, true, value),
        error => __hostComplete(identifier, false, String(error && error.message || error)));
  };
  globalThis.__hostDiscardPending = () => pending.clear();
  globalThis.__nativeLog = function () {}; // Do not log signed URLs or user credentials.
  const nativeHtmlResource = () => JSON.parse(nativeSync(JSON.stringify({method:'resource.html'})));
  const nativeCryptoResource = () => JSON.parse(nativeSync(JSON.stringify({method:'resource.crypto'})));
  globalThis.__nativeHtmlResource = nativeHtmlResource;
  globalThis.__nativeCryptoResource = nativeCryptoResource;
  Object.defineProperty(globalThis, 'cheerio', {
    configurable: true,
    get() { delete globalThis.cheerio; (0, eval)(nativeHtmlResource()); return globalThis.cheerio; },
    set(value) { Object.defineProperty(globalThis, 'cheerio', {value, configurable:true, writable:true}); }
  });
})();
