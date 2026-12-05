// Convert trusted user-supplied Widget/XPTV contracts without widening WeBox.define.
(function(g){'use strict';
const parse=v=>typeof v==='string'?JSON.parse(v):v;
const hash=v=>Widget.crypto.hash('SHA256',String(v)).slice(0,24);
const error=m=>{throw Error('WBX_ERROR:'+JSON.stringify({code:'UNSUPPORTED',message:m}));};
const isStream=m=>m.type==='stream'||m.id==='loadResource'||m.functionName==='loadResource'||m.isStream===true;
const automatic=new Set(['title','seriesName','type','mediaType','year','season','episode','tmdbId']);
const editable=new Set(['input','enumeration','count','folder','text','url','secret','number','boolean']);
function nativeField(p){if(!p.nativeField)return {};try{return typeof p.nativeField==='string'?JSON.parse(p.nativeField):p.nativeField;}catch(_){error('旧脚本字段描述无效');}}
function dependencies(p){
 const rawField=p.belongTo||p.dependencies||[];const raw=Array.isArray(rawField)?rawField:(rawField&&typeof rawField==='object'?[rawField]:[]);if(raw.length>16)error('旧脚本参数依赖过多或无效');
 const native=nativeField(p).showWhen;
 return raw.map(d=>{const name=d.paramName||d.name,rawValues=native?(native.oneOf||[native.equals]):(d.value??d.values??[]);const values=Array.isArray(rawValues)?rawValues:[rawValues];if(typeof name!=='string'||values.length>500)error('旧脚本参数依赖无效');return {name,values,numeric:!!native};});
}
function matches(value,expected,numeric){return value!==undefined&&expected.some(v=>numeric&&typeof v==='number'?String(value).trim()!==''&&Number.isFinite(Number(value))&&Number(value)===v:String(value)===String(v));}
function defaults(p,env,page=1,offset=0){
 if(p.type==='page')return String(Number(p.startPage)===0&&page>0?page-1:page);if(p.type==='offset')return String(offset);if(p.type==='userId')return env.userId||'';if(p.type==='configId')return env.configId||'';
 if(p.value!==undefined&&p.value!==null)return String(p.value);
 switch(p.type){case 'input':return p.placeholders?.[0]?.value==null?undefined:String(p.placeholders[0].value);case 'enumeration':return p.nativeField?undefined:p.enumOptions?.[0]?.value==null?undefined:String(p.enumOptions[0].value);case 'count':return '0';case 'folder':return '-1';case 'page':return String(Number(p.startPage)===0&&page>0?page-1:page);case 'offset':return String(offset);case 'language':return env.language||'';case 'timezone':return env.timezone||'';case 'userId':return env.userId||'';case 'configId':return env.configId||'';default:return undefined;}
}
function definitions(raw){if(!Array.isArray(raw)||raw.length>256)error('旧脚本参数声明过多');const seen=new Set();return raw.filter(p=>{if(!p||typeof p.name!=='string'||!p.name||p.name.length>120||['__proto__','prototype','constructor'].includes(p.name))error('旧脚本参数名无效');if(seen.has(p.name))return false;seen.add(p.name);dependencies(p);return true;});}
function assemble(raw,supplied,env,page=1,offset=0){
 const defs=definitions(raw),names=new Set(defs.map(p=>p.name)),extras=Object.fromEntries(Object.entries(supplied).filter(([k])=>!names.has(k))),enabled=(p,v)=>dependencies(p).every(d=>matches(v[d.name],d.values,d.numeric));
 let active=extras;
 for(let n=0;n<=defs.length;n++){const next=Object.assign(Object.create(null),extras);for(const p of defs)if(enabled(p,active)){const v=Object.hasOwn(supplied,p.name)?supplied[p.name]:defaults(p,env,page,offset);if(v!==undefined&&v!==null)next[p.name]=String(v);}if(JSON.stringify(next)===JSON.stringify(active)){active=next;break;}active=next;}
 for(let n=0;n<defs.length;n++)for(const p of defs)if(!enabled(p,active))delete active[p.name];
 const missing=defs.filter(p=>editable.has(p.type)&&enabled(p,active)&&(active[p.name]===undefined||!active[p.name].trim())&&(p.required===true||p.required==null&&p.type==='input'&&!Object.hasOwn(supplied,p.name)&&p.value!==''));
 return {values:active,missing};
}
function headers(h){if(h==null)return Object.create(null);if(typeof h!=='object'||Array.isArray(h))error('旧脚本请求头无效');const out=Object.create(null);for(const [k,v]of Object.entries(h)){if(!/^[!#$%&'*+.^_`|~0-9A-Za-z-]+$/.test(k)||!['string','number','boolean'].includes(typeof v)||typeof v==='number'&&!Number.isFinite(v)||/[\r\n]/.test(String(v)))error('旧脚本请求头无效');out[k]=String(v);}return out;}
function mergeHeaders(...values){const out=Object.create(null),names=new Map();for(const value of values)for(const [key,v]of Object.entries(headers(value))){const old=names.get(key.toLowerCase());if(old)delete out[old];out[key]=v;names.set(key.toLowerCase(),key);}return out;}

function sensitive(p){return p.sensitive===true||nativeField(p).sensitive===true||/secret|password/i.test(p.type||'')||/password|token|cookie|authorization|api.?key/i.test(p.name||'');}
function parameter(p,key){
 const secret=sensitive(p),descriptor=nativeField(p);
 const f={key,label:String(p.title||p.name).slice(0,80),type:p.type==='enumeration'?'select':secret?'secret':p.type==='number'||p.type==='count'?'number':p.type==='boolean'?'boolean':p.type==='url'?'url':'text',required:p.required===true};
 if(secret)f.sensitive=true;
 if(['text','secret','url'].includes(f.type))f.maxLength=descriptor.maxLength??8192;
 if(f.type==='number')for(const key of ['min','max','step'])if(descriptor[key]!==undefined)f[key]=descriptor[key];
 if(p.description)f.help=String(p.description).slice(0,1024);if(p.placeholder)f.placeholder=String(p.placeholder).slice(0,1024);
 if(f.type==='select'){f.options=(p.enumOptions||[]).slice(0,500).map((o,i)=>({label:String(o.title||o.label||(secret?'选项 '+(i+1):o.value)).slice(0,80),value:String(o.value??'')}));if(!f.options.length)error('旧脚本枚举参数缺少选项');}
 if(!secret){const v=defaults(p,{});if(v!==undefined){if(f.type==='number'){if(!Number.isFinite(Number(v)))error('旧脚本数字默认值无效');f.default=Number(v);}else if(f.type==='boolean')f.default=v===true||v==='true';else f.default=String(v);}}
 return f;
}
function entries(raw){
 raw=parse(raw);if(raw==null)return [];if(Array.isArray(raw))return raw;if(typeof raw!=='object')error('旧脚本返回了无法展示的格式');
 for(const key of ['items','data','results','list'])if(Array.isArray(raw[key]))return raw[key];return [raw];
}
function canonical(item){
 const value={...item};value.type=item.type||'url';value.link=String(item.link??item.id??'');value.videoUrl=String(item.videoUrl||item.url||'');value.posterPath=String(item.posterPath||item.coverUrl||item.posterUrl||item.poster||item.cover||'');value.mimeType=String(item.mimeType||item.contentType||item.mime||'');value.title=String([item.title,item.name,item.id].find(v=>v!==undefined&&v!==null&&String(v)!=='')??'未命名内容');value.isLive=item.isLive===true||item.mediaType==='live';value.isAudio=item.isAudio===true;value.headers=headers(item.headers);return value;
}
function origin(raw){try{return Widget.callSync('url.origin',{url:String(raw)});}catch(_){return '';}}
function processorSpec(raw){
 if(raw==null)return undefined;if(!raw||typeof raw!=='object'||Array.isArray(raw))error('旧脚本媒体处理器契约无效');
 const out={request:raw.request||'',response:raw.response||'',context:raw.context||{}};
 if(!out.request&&!out.response)error('旧脚本媒体处理器契约没有函数');
 for(const name of [out.request,out.response])if(typeof name!=='string'||name&&(!/^[A-Za-z_$][A-Za-z0-9_$]{0,127}$/.test(name)||/^__(?:wb|webox|host)/.test(name)||typeof g[name]!=='function'))error('旧脚本媒体处理器契约函数无效或不存在');
 if(!out.context||typeof out.context!=='object'||Array.isArray(out.context))error('旧脚本媒体处理器上下文无效');
 const context={__wbLegacyMedia:out};if(new TextEncoder().encode(JSON.stringify(context)).length>1024*1024)error('旧脚本媒体处理器上下文超过预算');
 return {request:out.request?'__wbLegacyMediaRequest':'',response:out.response?'__wbLegacyMediaResponse':'',context};
}
async function invokeProcessor(input,phase){
 const raw=input?.context?.__wbLegacyMedia;if(!raw)error('旧脚本媒体处理器上下文缺失');processorSpec(raw);const name=raw[phase];if(!name)error('旧脚本媒体处理器未声明此阶段');
 const result=parse(await g[name]({...input,context:raw.context||{}}));if(result==null)return {};if(typeof result!=='object'||Array.isArray(result))error('旧脚本媒体处理器返回格式无效');
 const out={...result};if(phase==='request'){if(out.headers!==undefined)out.headers=mergeHeaders(out.headers);if(out.url!==undefined&&typeof out.url!=='string')error('旧脚本媒体请求地址无效');}
 else{if(out.body!==undefined&&typeof out.body!=='string')error('旧脚本媒体正文必须为当前二进制句柄');if(out.mime!==undefined&&out.mimeType===undefined)out.mimeType=out.mime;if(out.mimeType!==undefined&&typeof out.mimeType!=='string')error('旧脚本媒体 MIME 无效');}
 return out;
}
g.__wbLegacyMediaRequest=input=>invokeProcessor(input,'request');
g.__wbLegacyMediaResponse=input=>invokeProcessor(input,'response');
function media(raw,metadata,inherited={headers:{},origin:''}){
 if(typeof raw==='string'&&/^https?:|^\//i.test(raw.trim()))raw={url:raw.trim()};else raw=parse(raw);
 const rows=Array.isArray(raw)?raw:Array.isArray(raw?.sources)?raw.sources:raw&&typeof raw==='object'?[raw]:raw==null?[]:error('旧脚本播放结果无效');
 if(rows.length>1000)error('旧脚本播放线路过多');const flags=[],sources=[];
 for(const [i,row]of rows.entries()){
  if(!row||typeof row!=='object')error('旧脚本播放线路无效');const processor=processorSpec(row.processor);
  const rawURL=String(row.url||row.videoUrl||''),manifest=typeof row.manifest==='string'?row.manifest.trimStart():'';if(!rawURL&&!manifest)continue;
  if(rawURL&&manifest||row.cenc&&(!rawURL||manifest||processor))error('旧脚本媒体描述不能混合 URL、内存清单或 CENC');
  const url=rawURL?(metadata.site?Widget.resolveUrl(rawURL,String(metadata.site)):rawURL):'',baseUrl=manifest?(metadata.site?Widget.resolveUrl(String(row.baseUrl||''),String(metadata.site)):String(row.baseUrl||'')):'';
  const ownHeaders=headers(row.headers),combined={...headers(inherited.headers)};
  if(!inherited.origin||inherited.origin!==origin(url||baseUrl))for(const key of Object.keys(combined)){if(/^(cookie|authorization|proxy-authorization)$/i.test(key)||/^referer$/i.test(key)&&!/^https?:\/\/[^\/?#]+\/?$/.test(combined[key]))delete combined[key];}
  const id=String(row.sourceId||row.id||i),description=String(row.sourceDescription||row.description||row.summary||''),source={id,name:String(row.name||row.title||'线路 '+(i+1)).slice(0,240),...(manifest?{manifest,baseUrl}:{url}),mime:String(row.mimeType||row.contentType||row.mime||''),headers:mergeHeaders(combined,ownHeaders),...(description?{summary:description.slice(0,65536)}:{}),...(typeof row.downloadable==='boolean'?{downloadable:row.downloadable}:{}),...(row.cenc?{cenc:row.cenc}:{})};
  sources.push(source);flags.push({id,isLive:row.isLive===true||row.mediaType==='live',isAudio:row.isAudio===true,audioSummary:String(row.audioSummary||description).slice(0,65536),...(processor?{processor}:{})});
 }
 __wbSetLegacyMediaInfo(flags);return {sources};
}
g.__wbAttachLegacy=function(options){
 const original=typeof WidgetMetadata==='object'?WidgetMetadata:null,xptv=options.protocol==='xptv';
 if(!original)error('旧脚本缺少 WidgetMetadata');
 let metadata=original;
 function modules(){return (metadata.modules||[]).filter(m=>!isStream(m)&&typeof g[m.functionName]==='function');}
 function resource(){return (metadata.modules||[]).find(m=>isStream(m)&&typeof g[m.functionName]==='function');}
 async function configure(ctx){if(xptv)metadata=await __weboxXptvConfigure({__xptv_config:ctx.settings.scriptConfig||'{}'});return modules();}
 const globalsDefs=definitions(original.globalParams||[]),resourceDef=(original.modules||[]).find(isStream);
 const originalModules=(original.modules||[]).filter(m=>!isStream(m)&&typeof g[m.functionName]==='function');
 const environment=()=>Widget.callSync('native.environment',{});
 const globalKeys=Object.fromEntries(globalsDefs.filter(p=>editable.has(p.type)).map(p=>[p.name,p.name==='__xptv_config'?'scriptConfig':'g_'+hash(p.name)]));
 const resourceKeys=Object.fromEntries((resourceDef?.params||[]).filter(p=>editable.has(p.type)&&!automatic.has(p.name)&&!globalKeys[p.name]).map(p=>[p.name,'r_'+hash(p.name)]));
 const browserKeys=originalModules.map((m,i)=>Object.fromEntries((m.params||[]).filter(p=>editable.has(p.type)&&(p.type!=='enumeration'||sensitive(p))&&!globalKeys[p.name]).map(p=>[p.name,'b'+i+'_'+hash(p.name)])));
 const searchKeys=Object.fromEntries((original.search?.params||[]).filter(p=>editable.has(p.type)&&(p.type!=='enumeration'||sensitive(p))&&p.type!=='input'&&!globalKeys[p.name]).map(p=>[p.name,'s_'+hash(p.name)]));
 function conditions(p,keyMap,defs,resource=false,visited=new Set()){
  if(visited.has(p.name))return [{key:'legacyNever',oneOf:['never']}];const next=new Set(visited);next.add(p.name);let out=[];
  for(const d of dependencies(p)){
   const key=keyMap[d.name]||globalKeys[d.name];
   if(key)out.push(d.values.length?{key,oneOf:d.values}:{key:'legacyNever',oneOf:['never']});
   else if(resource&&automatic.has(d.name))out.push(d.values.length?{key:'legacyContext_'+d.name,oneOf:d.values}:{key:'legacyNever',oneOf:['never']});
   else{const parent=defs.find(f=>f.name===d.name);if(parent&&!editable.has(parent.type)&&matches(defaults(parent,environment()),d.values,d.numeric))out.push(...conditions(parent,keyMap,defs,resource,next));else out.push({key:'legacyNever',oneOf:['never']});}
  }
  if(out.length>16)error('旧脚本复合参数依赖超过预算');return out;
 }
 function rule(p,keyMap,defs,extra=[],resource=false){const home={};for(const o of p.enumOptions||[])if(typeof o.home==='boolean')home[String(o.value)]=o.home;return {conditions:extra.concat(conditions(p,keyMap,defs,resource)),required:p.required===true,...(keyMap===globalKeys&&(automatic.has(p.name)||p.name==='keyword')?{context:'legacyContext_'+p.name}:{}),...(Object.keys(home).length?{home}:{})};}
 const settings=[{key:'scriptConfig',label:'旧脚本配置 JSON',type:'secret',maxLength:8192}],settingRules={scriptConfig:{conditions:[],required:false}};
 if(!xptv)for(const p of globalsDefs){if(!editable.has(p.type))continue;const key=globalKeys[p.name];if(key==='scriptConfig')continue;const f=parameter(p,key);f.required=false;settings.push(f);settingRules[key]=rule(p,globalKeys,globalsDefs);}
 for(const p of resourceDef?.params||[]){const key=resourceKeys[p.name];if(!key)continue;const f=parameter(p,key);f.required=false;settings.push(f);settingRules[key]=rule(p,resourceKeys,globalsDefs.concat(resourceDef.params||[]),[{key:'legacyContext_operation',oneOf:['resource']}],true);}
 originalModules.forEach((m,i)=>(m.params||[]).forEach(p=>{const key=browserKeys[i][p.name];if(!key)return;const f=parameter(p,key);f.required=false;f.label=String((m.title||m.id||'分类')+' · '+f.label).slice(0,80);settings.push(f);settingRules[key]=rule(p,browserKeys[i],globalsDefs.concat(m.params||[]),[{key:'legacyContext_operation',oneOf:['browse']},{key:'legacyContext_module',oneOf:[String(i)]}]);}));
 for(const p of original.search?.params||[]){const key=searchKeys[p.name];if(!key)continue;const f=parameter(p,key);f.required=false;settings.push(f);settingRules[key]=rule(p,searchKeys,globalsDefs.concat(original.search.params||[]),[{key:'legacyContext_operation',oneOf:['search']}]);}
 function supplied(ctx,keyMap){const values=Object.create(null);for(const [name,key]of Object.entries(keyMap))if(__wbLegacyHasInput(key)&&Object.hasOwn(ctx.settings,key))values[name]=String(ctx.settings[key]);return values;}
 function checked(ctx,result,keyMap){if(result.missing.length)ctx.fail('CONFIG_REQUIRED','请填写来源的必需参数',{fields:result.missing.map(p=>keyMap[p.name]||globalKeys[p.name]).filter(Boolean)});return result.values;}
 function globals(ctx,extra={},page=1,offset=0){const values=Object.assign(supplied(ctx,globalKeys),extra);if(xptv)values.__xptv_config=ctx.settings.scriptConfig||'{}';return checked(ctx,assemble(metadata.globalParams||[],values,environment(),page,offset),globalKeys);}
 const folderItemsForRestore=new Map();
 const dynamicCache=new Map();let dynamicLoaded=false;
 function dynamicKey(rows,input=__wbLegacyBrowseInput()){
  const searching=input.keyword!==undefined&&String(input.keyword).trim()!=='';
  const index=Number(input.module||0),module=searching?metadata.search:rows[index]||rows[0];
  const category=(module?.params||[]).find(p=>p.type==='enumeration'&&!sensitive(p)),categoryIndex=(module?.params||[]).indexOf(category),field=searching?'q_'+categoryIndex:'p'+index+'_'+categoryIndex;
  return hash(JSON.stringify([options.revision||original.version||'',metadata.id||options.id,xptv?String($config_str||''):'',searching,module?.id||module?.functionName,input[field]??category?.value??category?.enumOptions?.[0]?.value??'']));
 }
 function dynamicParams(raw){
  if(!Array.isArray(raw)||raw.length>24||new TextEncoder().encode(JSON.stringify(raw)).length>32768)error('动态筛选字段超过预算');const names=new Set();
  return raw.map(p=>{if(!p||p.type!=='enumeration'||typeof p.name!=='string'||!p.name.startsWith('__xptv_filter:')||p.name.length>120||/[\x00-\x1f\x7f]/.test(p.name)||['__proto__','constructor','prototype'].includes(p.name.slice(14))||names.has(p.name)||sensitive(p))error('动态筛选字段无效、重复或包含敏感配置');names.add(p.name);if(!Array.isArray(p.enumOptions)||p.enumOptions.length<1||p.enumOptions.length>500)error('动态筛选选项超过预算');const field=parameter(p,'dynamic');if(field.default!==undefined&&!field.options.some(o=>o.value===field.default))error('动态筛选默认值不在选项内');return {name:p.name,title:String(p.title||p.name).slice(0,80),type:'enumeration',enumOptions:field.options.map(o=>({title:o.label,value:o.value})),...(field.default!==undefined?{value:field.default}:{})};});
 }
 async function loadDynamic(ctx){
  if(dynamicLoaded)return;dynamicLoaded=true;
  try{const stored=await ctx.store.get('legacy:dynamic-filters');if(stored?.version!==1||!Array.isArray(stored.rows)||stored.rows.length>8)return;for(const row of stored.rows)if(typeof row.key==='string'&&/^[0-9a-f]{24}$/.test(row.key))dynamicCache.set(row.key,dynamicParams(row.params));}
  catch(_){dynamicCache.clear();}
 }
 async function setDynamic(ctx,key,raw){
  const params=dynamicParams(raw);dynamicCache.delete(key);dynamicCache.set(key,params);while(dynamicCache.size>8)dynamicCache.delete(dynamicCache.keys().next().value);
  try{await ctx.store.set('legacy:dynamic-filters',{version:1,rows:[...dynamicCache].map(([key,params])=>({key,params}))});}catch(_){ctx.log('warn','动态筛选缓存未保存；当前会话仍可使用');}
 }
 async function filters(ctx){
  const rows=await configure(ctx);await loadDynamic(ctx);if(!rows.length){if(resource()){__wbSetLegacyFieldRules('filters',{});return [];}error('该旧脚本没有可浏览模块或片源接口');}
  const fields=[{key:'module',label:'分类',type:'select',default:'0',options:rows.map((m,i)=>({label:String(m.title||m.id||'分类').slice(0,80),value:String(i)}))}],rules={};
  rows.forEach((m,mi)=>{
   const keys=Object.fromEntries((m.params||[]).filter(p=>p.type==='enumeration'&&!sensitive(p)).map((p,pi)=>[p.name,'p'+mi+'_'+(m.params||[]).indexOf(p)]));
   (m.params||[]).forEach((p,pi)=>{if(p.type!=='enumeration'||sensitive(p)||!p.enumOptions?.length)return;const key='p'+mi+'_'+pi,f=parameter(p,key);f.type='select';f.showWhen={key:'module',equals:String(mi)};delete f.maxLength;fields.push(f);rules[key]=rule(p,{...browserKeys[mi],...keys},globalsDefs.concat(m.params||[]),[{key:'module',oneOf:[String(mi)]}]);});
  });
  const search=metadata.search;
  if(search)for(const [pi,p]of (search.params||[]).entries())if(p.type==='enumeration'&&!sensitive(p)&&p.enumOptions?.length){const key='q_'+pi,f=parameter(p,key);f.type='select';f.searchable=true;delete f.maxLength;fields.push(f);const keys=Object.fromEntries((search.params||[]).map((p,i)=>[p.name,p.type==='enumeration'?'q_'+i:searchKeys[p.name]]).filter(([,k])=>k));rules[key]=rule(p,keys,globalsDefs.concat(search.params||[]));}
  const input=__wbLegacyBrowseInput(),dynamic=dynamicCache.get(dynamicKey(rows,input))||[],searching=input.keyword!==undefined&&String(input.keyword).trim()!=='';
  for(const p of dynamic){const key='d_'+hash(dynamicKey(rows,input)+'|'+p.name),f=parameter(p,key);f.type='select';if(searching)f.searchable=true;delete f.maxLength;fields.push(f);rules[key]=rule(p,{},[],[]);}
  if(fields.length>64)error('旧脚本筛选字段超过 64 项');__wbSetLegacyFieldRules('filters',rules);return fields;
 }
 async function remember(ctx,raw){const item=canonical(raw),link=String(item.link||item.videoUrl||''),id=hash(item.id||link||item.title);item.legacyRoute={root:{id,title:item.title.slice(0,240)},folders:[]};await ctx.store.set('legacy:item:'+id,item);__wbSetLegacyItemInfo(id,item.type==='folder'||!!item.childItems?.length||!!item.episodeItems?.length,item.legacyRoute);const poster=item.posterPath?(metadata.site?Widget.resolveUrl(item.posterPath,String(metadata.site)):item.posterPath):'';return {id,title:item.title.slice(0,240),kind:item.isLive?'live':'unknown',poster,subtitle:String(item.description||item.subtitle||'').slice(0,1024)};}
 async function list(ctx,req,searching){
 const rows=await configure(ctx),number=req.cursor===null?1:Number(req.cursor);if(!Number.isSafeInteger(number)||number<1||number>10000)error('旧脚本分页无效');
 const mi=Number(req.filters?.module||0),m=searching?metadata.search:rows[mi]||rows[0],values=Object.assign(Object.create(null),globals(ctx,searching?{keyword:req.query||''}:{},number,(number-1)*20),supplied(ctx,searching?searchKeys:browserKeys[mi]||{})),keys={...globalKeys,...(searching?searchKeys:browserKeys[mi]||{})};
 for(const [i,p]of (m?.params||[]).entries()){const key=searching?'q_'+i:'p'+mi+'_'+i;if(p.type==='enumeration'&&!sensitive(p)){keys[p.name]=key;if(Object.hasOwn(req.filters||{},key))values[p.name]=req.filters[key];}if(searching&&p.type==='input')values[p.name]=req.query||'';}
 const contextKey=dynamicKey(rows),dynamic=dynamicCache.get(contextKey)||[];for(const p of dynamic){const key='d_'+hash(contextKey+'|'+p.name);if(Object.hasOwn(req.filters||{},key))values[p.name]=req.filters[key];else if(p.value!==undefined)values[p.name]=p.value;}
 if(searching)values.keyword=req.query||'';values.page=String(number);values.offset=String((number-1)*20);
 // A declared page parameter must use its own startPage/offset default, not the generic alias.
 for(const p of (metadata.globalParams||[]).concat(m?.params||[]))if(p.type==='page'||p.type==='offset')delete values[p.name];
 const params=checked(ctx,assemble((metadata.globalParams||[]).concat(m?.params||[]),values,environment(),number,(number-1)*20),keys);
 const name=m?.functionName;if(typeof g[name]!=='function')error('旧脚本模块函数不存在');const raw=parse(await g[name](params)),items=entries(raw);
 if(xptv&&raw?.filters!==undefined){await setDynamic(ctx,contextKey,raw.filters);__wbReplaceLegacyFilters(await filters(ctx));}
 if(items.length>10000)error('旧脚本列表过多');const result=[];for(const item of items)if(item&&typeof item==='object')result.push(await remember(ctx,item));return {items:result,nextCursor:raw?.hasMore===false||items.length===0?null:String(number+1)};
 }
 async function detail(ctx,req){
 await configure(ctx);const original=await ctx.store.get('legacy:item:'+req.id);if(!original)error('旧脚本收藏需要先刷新原列表以恢复私有映射');
 let raw;if(original.videoUrl||Array.isArray(original.childItems)||Array.isArray(original.episodeItems))raw=original;else if(typeof loadDetail==='function')raw=parse(await loadDetail(String(original.link||original.id||'')));else raw=original;
 const returned=entries(raw),single=returned.length===1?returned[0]:null,leaf=single&&!single.childItems?.length&&!single.episodeItems?.length&&!single.relatedItems?.length&&!single.overview&&!single.posterPath&&!single.coverUrl&&!single.posterUrl&&(single.videoUrl||single.url||(single.type||'url')==='url'&&single.link&&single.link!==original.link);
 let item={...original};if(single&&!leaf&&single.type!=='folder'){const normalized=canonical(single);for(const [k,v]of Object.entries(normalized))if(v!==undefined&&v!==null&&v!=='')item[k]=v;item.title=single.title||single.name||original.title;item.posterPath=normalized.posterPath||original.posterPath;item.link=normalized.link||original.link;item.headers=mergeHeaders(original.headers,single.headers);item.isLive=original.isLive||normalized.isLive;item.isAudio=original.isAudio||normalized.isAudio;}
 const metadataSingle=single&&!leaf&&single.type!=='folder';
 const groups=new Map(),remembered=new Set();let count=0,folders=0;
 function children(v){if(Array.isArray(v))return v;if(v&&typeof v==='object'){if(v.episodeItems?.length)return v.episodeItems;if(Array.isArray(v.childItems))return v.childItems;for(const k of ['items','data','results','list'])if(Array.isArray(v[k]))return v[k];if(v.relatedItems?.length&&!v.videoUrl&&!v.url)return [];return [v];}return [];}
 const folderItems=[];
 async function visit(values,path,depth,ancestors,parent){
 if(depth>8)error('旧脚本目录超过 8 层');for(const raw of values){if(!raw||typeof raw!=='object')error('旧脚本选集格式无效');const e=canonical(raw),folder=e.type==='folder'||Array.isArray(raw.childItems)||Array.isArray(raw.episodeItems),group=String(e.episodeGroup||path||(e.title.includes(' · ')?e.title.split(' · ')[0]:'默认线路'));
 const inherited=mergeHeaders(parent.headers,e.headers),headerOrigin=origin(parent.link)||origin(metadata.site);
 if(folder){
  if(++folders>500)error('单层目录超过 500 项');const key=String(e.link||e.id||'');if(key&&ancestors.has(key))error('旧脚本目录循环引用');
  const id=hash(req.id+'|folder|'+String(e.id||e.link||e.title));e.headers=inherited;e.isLive=e.isLive||parent.isLive;e.isAudio=e.isAudio||parent.isAudio;
  e.legacyPath=(parent.legacyPath||[]).concat(e.title);e.legacyAncestors=[...ancestors];const route=parent.legacyRoute||{root:{id:req.id,title:original.title.slice(0,240)},folders:[]};e.legacyRoute={root:route.root,folders:route.folders.concat({id,title:e.title.slice(0,240)})};if(e.legacyPath.length>8)error('旧脚本目录超过 8 层');
  await ctx.store.set('legacy:item:'+id,e);__wbSetLegacyItemInfo(id,true,e.legacyRoute);
  const poster=e.posterPath?(metadata.site?Widget.resolveUrl(e.posterPath,String(metadata.site)):e.posterPath):'';
  folderItems.push({id,title:e.title.slice(0,240),kind:e.isLive?'live':'unknown',poster,subtitle:String(e.description||'').slice(0,1024)});continue;
 }
 if(++count>10000)error('旧脚本选集过多');e.legacyOwnHeaders=e.headers;e.legacyParentHeaders=parent.headers;e.legacyHeaderOrigin=headerOrigin;e.headers=inherited;e.isLive=e.isLive||parent.isLive;e.isAudio=e.isAudio||parent.isAudio;e.legacyContentId=req.id;
 const id=hash(e.id||e.link||e.videoUrl||e.title);await ctx.store.set('legacy:episode:'+req.id+':'+hash(group)+':'+id,e);if(!remembered.has(id)){remembered.add(id);await ctx.store.set('legacy:episode:'+id,e);}if(!groups.has(group))groups.set(group,[]);groups.get(group).push({id,name:e.title.slice(0,240),...(e.description?{subtitle:String(e.description).slice(0,1024)}:{})});
 }}
 const rows=original.type==='folder'&&raw===original?children(original):metadataSingle?children(item):returned,ancestors=new Set(item.legacyAncestors||[]);if(item.link||item.id)ancestors.add(String(item.link||item.id));
 await visit(rows,(item.legacyPath||[]).join(' / '),item.legacyPath?.length||0,ancestors,item);__wbSetLegacyFolderItems(req.id,folderItems);folderItemsForRestore.delete(req.id);folderItemsForRestore.set(req.id,folderItems);while(folderItemsForRestore.size>16)folderItemsForRestore.delete(folderItemsForRestore.keys().next().value);

 const poster=item.posterPath?(metadata.site?Widget.resolveUrl(item.posterPath,String(metadata.site)):item.posterPath):'';
 return {id:req.id,title:String(item.title||original.title).slice(0,240),kind:item.isLive?'live':'unknown',poster,summary:String(item.overview||item.description||raw?.overview||'').slice(0,65536),groups:[...groups].map(([name,episodes])=>({id:hash(name),name,episodes}))};
 }
 async function play(ctx,req){
 await configure(ctx);const item=await ctx.store.get('legacy:episode:'+req.contentId+':'+req.groupId+':'+req.episodeId);if(!item||item.legacyContentId!==req.contentId)error('旧脚本选集映射已失效，请重新打开详情恢复');
 if(item.videoUrl)return media([{url:item.videoUrl,name:item.title,mimeType:item.mimeType,isLive:item.isLive,isAudio:item.isAudio,description:item.description,headers:item.legacyOwnHeaders||{}}],metadata,{headers:item.legacyParentHeaders||{},origin:item.legacyHeaderOrigin||origin(item.link)});
 const identity={id:String(item.id||''),link:String(item.link||item.id||''),title:String(item.title||'')},effective={...ctx,settings:__wbLegacySettingsForIdentity(identity)},m=resource(),name=m?.functionName||(typeof loadResource==='function'?'loadResource':'');
 if(!name)return {sources:[]};const values=Object.assign(Object.create(null),globals(effective,identity),supplied(effective,resourceKeys),identity,{__weboxRefresh:String(req.refresh===true)});
 const params=checked(effective,assemble((metadata.globalParams||[]).concat(m?.params||[]),values,environment()),{...globalKeys,...resourceKeys});const result=await g[name](params);
 return media(result,metadata,{headers:item.headers||{},origin:origin(item.link)||item.legacyHeaderOrigin});
 }
 async function resolve(ctx,request){await configure(ctx);const m=resource();if(!m)error('旧脚本未声明片源解析函数');const automaticValues=Object.fromEntries(Object.entries(request).filter(([,v])=>String(v).trim()!==''));const values=Object.assign(Object.create(null),globals(ctx,automaticValues),supplied(ctx,resourceKeys),automaticValues);
 const params=checked(ctx,assemble((metadata.globalParams||[]).concat(m.params||[]),values,environment()),{...globalKeys,...resourceKeys});params.__weboxRefresh='true';return media(await g[m.functionName](params),metadata);}
 const source={api:'1.4',id:options.id,name:options.name,version:'1.0.0',allowHttp:true,requires:['html','crypto','memoryHls','cencMp4','binary','mediaProcessor'],settings:{fields:settings},filters,list:(c,r)=>list(c,r,false),detail,play};
 if(metadata.search&&typeof g[metadata.search.functionName]==='function'||xptv&&typeof search==='function')source.search=(c,r)=>list(c,r,true);
 if(['podcast','radio','live'].includes(original.sourceCategory))source.category=original.sourceCategory;
 WeBox.define(source);__wbSetLegacyFieldRules('settings',settingRules);
 g.__wbLegacyRestoreItem=async(ctx,target)=>{
  if(await ctx.store.get('legacy:item:'+target.id))return {restored:true};
  if(target.route&&target.route.root.id!==target.id){
   const root=target.route.root,restored=await g.__wbLegacyRestoreItem(ctx,{id:root.id,title:root.title});if(!restored.restored)return restored;
   let current=root.id;for(const expected of target.route.folders){await detail(ctx,{id:current});const folders=folderItemsForRestore.get(current)||[],next=folders.find(f=>f.id===expected.id&&f.title===expected.title);if(!next)return {restored:false};current=next.id;}
   return {restored:current===target.id&&!!await ctx.store.get('legacy:item:'+target.id)};
  }
  await configure(ctx);const search=metadata.search&&typeof g[metadata.search.functionName]==='function',m=search?metadata.search:modules()[0];if(!m)return {restored:false};
  let previous='';for(let page=1;page<=2;page++){
   const values=Object.assign(Object.create(null),globals(ctx,search?{keyword:target.title.slice(0,200)}:{}),supplied(ctx,search?searchKeys:browserKeys[0]||{}));if(search)for(const p of m.params||[])if(p.type==='input')values[p.name]=target.title.slice(0,200);
   const params=checked(ctx,assemble((metadata.globalParams||[]).concat(m.params||[]),values,environment(),page,(page-1)*20),globalKeys),raw=parse(await g[m.functionName](params)),rows=entries(raw);
   if(rows.length>1000)error('恢复目录超过单页预算');const ids=[];for(const row of rows){const candidate=await remember(ctx,row);ids.push(candidate.id);if(candidate.id===target.id)return {restored:true};}
   const fingerprint=JSON.stringify(ids);if(!rows.length||raw?.hasMore===false||fingerprint===previous)break;previous=fingerprint;
   if(!(m.params||[]).some(p=>p.type==='page'||p.type==='offset'))break;
  }return {restored:false};
 };
 g.__wbLegacyRestoreEpisode=async(ctx,target)=>{
  const id=target.identity;let current=id.contentId,remaining=target.group.split(' / ').map(v=>v.trim()).filter(Boolean);
  for(let step=0;step<=8;step++){
   const data=await detail(ctx,{id:current});const matches=[];
   for(const group of data.groups)for(const episode of group.episodes)if(episode.id===id.episodeId&&episode.name===target.title&&(!target.group||group.name===target.group)){
    const item=await ctx.store.get('legacy:episode:'+current+':'+group.id+':'+episode.id);if(item)matches.push(item);
   }
   if(matches.length===1){const item=matches[0];await ctx.store.set('legacy:episode:'+id.contentId+':'+id.groupId+':'+id.episodeId,{...item,legacyContentId:id.contentId});return {restored:true,episode:{id:JSON.stringify([id.contentId,id.groupId,id.episodeId]),title:target.title,link:'webox:episode:'+encodeURIComponent(JSON.stringify(id)),posterPath:'',episodeGroup:target.group||'默认线路',isLive:!!item.isLive,isAudio:!!item.isAudio}};}
   if(matches.length>1)return {restored:false};
   const folders=folderItemsForRestore.get(current)||[];let next=remaining.length?folders.filter(f=>f.title.trim()===remaining[0]):[];
   if(next.length===1)remaining.shift();else if(folders.length===1)next=folders;else return {restored:false};
   if(!next.length||step===8)return {restored:false};current=next[0].id;
  }return {restored:false};
 };
 g.__wbValidateLegacyConfiguration=(ctx,raw)=>{
  const extra=Object.fromEntries(Object.entries(raw).filter(([k,v])=>!['operation','module'].includes(k)&&String(v).trim()!==''));
  if(raw.operation==='search')extra.keyword=raw.keyword||'';
  const global=globals(ctx,extra),m=raw.operation==='resource'?resource():raw.operation==='search'?metadata.search:modules()[Number(raw.module||0)],keys=raw.operation==='resource'?resourceKeys:raw.operation==='search'?searchKeys:browserKeys[Number(raw.module||0)]||{};
  const values=Object.assign(Object.create(null),global,supplied(ctx,keys),extra);
  if(raw.operation==='search')for(const p of m?.params||[])if(p.type==='input')values[p.name]=raw.keyword||'';
  checked(ctx,assemble((metadata.globalParams||[]).concat((m?.params||[]).filter(p=>p.type!=='enumeration'||sensitive(p))),values,environment()),{...globalKeys,...keys});
 };
 if(resourceDef&&typeof g[resourceDef.functionName]==='function')__wbRegisterLegacyResource(resolve,modules().length>0);
};
})(globalThis);
