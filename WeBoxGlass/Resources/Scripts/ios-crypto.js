// Keep general crypto operations inside the interruptible, memory-limited interpreter.
// CryptoJS itself is the same licensed bundle used by the Android host.
(function () {
  const native = globalThis.__nativeSync;
  let fullCTR;
  function ctrMode() {
    if (fullCTR) return fullCTR;
    const mode = CryptoJS.lib.BlockCipherMode.extend();
    mode.Encryptor = mode.extend({processBlock(words, offset) {
      if (this._iv) { this._counter = this._iv.slice(); this._iv = undefined; }
      const stream = this._counter.slice();
      this._cipher.encryptBlock(stream, 0);
      // Match the Android/JCA 128-bit counter, including carries across word boundaries.
      for (let i = this._cipher.blockSize - 1; i >= 0; i--) {
        this._counter[i] = (this._counter[i] + 1) | 0;
        if (this._counter[i] !== 0) break;
      }
      for (let i = 0; i < this._cipher.blockSize; i++) words[offset+i] ^= stream[i];
    }});
    mode.Decryptor = mode.Encryptor;
    fullCTR = mode;
    return mode;
  }
  function encoding(name) {
    const names = {utf8:'Utf8',latin1:'Latin1',binary:'Latin1',hex:'Hex',base64:'Base64'};
    const key = names[String(name).toLowerCase().replace(/-/g, '')];
    if (!key) throw Error('不支持的字节编码');
    return CryptoJS.enc[key];
  }
  function bytes(text, name) {
    text = String(text);
    const format = String(name).toLowerCase().replace(/-/g, '');
    if (text.length > 8 * 1024 * 1024) throw Error('加解密内容过大');
    if (format === 'hex' && !/^(?:[0-9a-f]{2})*$/i.test(text)) throw Error('Hex 格式不正确');
    if (format === 'base64' && !/^(?:[A-Za-z0-9+/]{4})*(?:[A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?$/.test(text)) throw Error('Base64 格式不正确');
    return encoding(name).parse(text);
  }
  function execute(method, p) {
    if (method === 'crypto.encode') return encoding(p.to || 'base64').stringify(bytes(p.text, p.from || 'utf8'));
    if (method === 'crypto.hash' || method === 'crypto.hmac') {
      const name = String(p.algorithm || 'SHA256').toUpperCase().replace(/-/g, '');
      if (!['MD5','SHA1','SHA256','SHA384','SHA512'].includes(name)) throw Error('不支持的摘要算法');
      const input = bytes(p.text, p.inputEncoding || 'utf8');
      const result = method === 'crypto.hash' ? CryptoJS[name](input) : CryptoJS['Hmac'+name](input, bytes(p.key, p.keyEncoding || 'utf8'));
      return encoding(p.outputEncoding || 'hex').stringify(result);
    }
    const mode = String(p.mode || 'CBC').toUpperCase();
    if (!['CBC','ECB','CTR'].includes(mode)) throw Error('不支持的 AES 模式');
    const padding = String(p.padding || (mode === 'CTR' ? 'NoPadding' : 'Pkcs7')).toUpperCase();
    if (!['PKCS7','PKCS5PADDING','PKCS7PADDING','NOPADDING'].includes(padding)) throw Error('不支持的 AES 填充');
    if (mode === 'CTR' && padding !== 'NOPADDING') throw Error('CTR 需要 NoPadding');
    const key = bytes(p.key, p.keyEncoding || 'utf8');
    if (![16,24,32].includes(key.sigBytes)) throw Error('AES 密钥需要 16、24 或 32 字节');
    const iv = bytes(p.iv || '', p.ivEncoding || 'utf8');
    if (mode !== 'ECB' && iv.sigBytes !== 16) throw Error('AES IV 需要 16 字节');
    const input = bytes(p.text, p.inputEncoding || (p.decrypt ? 'base64' : 'utf8'));
    if (mode !== 'CTR' && (p.decrypt || padding === 'NOPADDING') && input.sigBytes % 16 !== 0) throw Error('AES 内容不是完整分组');
    if (p.decrypt && padding !== 'NOPADDING' && mode !== 'CTR' && input.sigBytes === 0) throw Error('AES 密文为空');
    // Validate PKCS7 ourselves: CryptoJS's built-in unpad does not validate all bytes.
    const options = {iv,mode:mode === 'CTR' ? ctrMode() : CryptoJS.mode[mode],padding:CryptoJS.pad.NoPadding};
    let output;
    if (p.decrypt) {
      output = CryptoJS.AES.decrypt({ciphertext:input}, key, options);
      if (padding !== 'NOPADDING') {
        const last = output.sigBytes - 1;
        const count = (output.words[last >>> 2] >>> (24 - (last % 4)*8)) & 255;
        if (count < 1 || count > 16 || count > output.sigBytes) throw Error('AES 填充无效');
        for (let i = output.sigBytes-count; i < output.sigBytes; i++) {
          if (((output.words[i >>> 2] >>> (24-(i%4)*8)) & 255) !== count) throw Error('AES 填充无效');
        }
        output.sigBytes -= count; output.clamp();
      }
    } else {
      if (padding !== 'NOPADDING') CryptoJS.pad.Pkcs7.pad(input, 4);
      output = CryptoJS.AES.encrypt(input, key, options).ciphertext;
    }
    return encoding(p.outputEncoding || (p.decrypt ? 'utf8' : 'base64')).stringify(output);
  }
  const wrapped = function (request) {
    const value = JSON.parse(request);
    const p = value.params || {};
    // Stable source/episode IDs need only UTF-8 to hex and can be hashed without nested library evaluation.
    if (value.method === 'crypto.hash' && String(p.algorithm || 'SHA256').toUpperCase().replace(/-/g, '') === 'SHA256'
        && String(p.inputEncoding || 'utf8').toLowerCase().replace(/-/g, '') === 'utf8'
        && String(p.outputEncoding || 'hex').toLowerCase() === 'hex')
      return native(JSON.stringify({method:'crypto.sha256UTF8',params:{text:String(p.text)}}));
    if (value.method === 'crypto.aes' && String((value.params || {}).mode || '').toUpperCase() === 'GCM')
      return native(request);
    if (['crypto.aes','crypto.hash','crypto.hmac','crypto.encode'].includes(value.method))
      return JSON.stringify(execute(value.method, value.params || {}));
    return native(request);
  };
  globalThis.__nativeSync = wrapped;
  if (typeof globalThis.__wbSetNativeSync === 'function') globalThis.__wbSetNativeSync(wrapped);
})();
