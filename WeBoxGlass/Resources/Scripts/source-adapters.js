// Built-in type adapters. Endpoints/playlists are user data, not bundled defaults.
(function(g){
'use strict';
const MAX=2*1024*1024, DOC='__webox_m3u_document';
function fail(code,text){throw Error('WBX_ERROR:'+JSON.stringify({code,message:text}));}
function text(raw){const value=String(raw||'').replace(/^\uFEFF/,'').trim();if(!value||encodeURIComponent(value).replace(/%[0-9A-F]{2}/g,"x").length>MAX)fail('INVALID_RESPONSE','来源为空或超过 2 MiB');return value;}
function http(raw,base){try{const value=String(raw||'').trim().replace(/&amp;/g,'&');if(!value)return '';const url=base?Widget.callSync('url.resolve',{url:value,base}):value;return Widget.callSync('url.validate',{url,allowHttp:true});}catch(_){return '';}}
function hash(value){return Widget.crypto.hash('SHA256',String(value));}
function cleanHeaders(raw){const result=Object.create(null),names=new Map();let used=0;for(const [name,item] of Object.entries(raw||{})){const value=String(item);if(!/^[!#$%&'*+.^_`|~0-9A-Za-z-]+$/.test(name)||/[\x00-\x08\x0a-\x1f\x7f]/.test(value)||value.length>4096)continue;let cost;try{cost=encodeURIComponent(name+value).replace(/%[0-9A-F]{2}/g,'x').length;}catch(_){continue;}const lower=name.toLowerCase(),old=names.get(lower),prior=old?encodeURIComponent(old+result[old]).replace(/%[0-9A-F]{2}/g,'x').length:0;if(used-prior+cost>64*1024)continue;if(old)delete result[old];names.set(lower,name);result[name]=value;used=used-prior+cost;if(Object.keys(result).length>=64)break;}return result;}

function parseAttrs(segment){const out={};const re=/([\w-]+)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s]+))/g;let match;while((match=re.exec(segment)))out[match[1].toLowerCase()]=match[2]||match[3]||match[4]||'';return out;}
function parseCatchup(attrs,defaults){
 const rawSource=String(attrs['catchup-source']||defaults.source||'').trim();
 if(!rawSource||rawSource.length>4096)return null;
 const mode=String(attrs['catchup']||defaults.mode||'').trim().toLowerCase();
 if(mode&&mode!=='default'&&mode!=='append')return null;
 const rawDays=String(attrs['catchup-days']||attrs['tvg-rec']||defaults.days||'').trim();
 const days=rawDays?Number.parseInt(rawDays,10):5;
 if(!Number.isInteger(days)||days<=0)return null;
 const rawCorr=Number(attrs['catchup-correction']??defaults.correction??0);
 const correction=Number.isFinite(rawCorr)&&rawCorr>=-24&&rawCorr<=24?rawCorr:0;
 return {append:mode==='append',source:rawSource,days:Math.min(30,days),correction};
}
function formatUtc(sec,pattern){
 if(!pattern)return String(Math.floor(sec));
 const d=new Date(Math.floor(sec)*1000),pad=n=>String(n).padStart(2,'0');
 const vals={yyyy:String(d.getUTCFullYear()),Y:String(d.getUTCFullYear()),MM:pad(d.getUTCMonth()+1),m:pad(d.getUTCMonth()+1),dd:pad(d.getUTCDate()),d:pad(d.getUTCDate()),HH:pad(d.getUTCHours()),H:pad(d.getUTCHours()),mm:pad(d.getUTCMinutes()),M:pad(d.getUTCMinutes()),ss:pad(d.getUTCSeconds()),S:pad(d.getUTCSeconds())};
 return pattern.replace(/yyyy|MM|dd|HH|mm|ss|[YmdHMS]/g,tok=>vals[tok]??tok);
}
function resolveCatchupUrl(baseUrl,catchup,startSec,endSec){
 if(!catchup||!catchup.source||endSec<=startSec)return '';
 const offset=Math.round((catchup.correction||0)*3600);
 const s=Math.floor(startSec)+offset,e=Math.floor(endSec)+offset,dur=Math.max(1,Math.floor(endSec-startSec)),nowSec=Math.floor(Date.now()/1000);
 let replaced=false;
 const body=catchup.source.replace(/\$?\{([^{}]+)\}/g,(_,token)=>{
  replaced=true;
  if(token.startsWith('(b)'))return formatUtc(s,token.slice(3));
  if(token.startsWith('(e)'))return formatUtc(e,token.slice(3));
  const cut=token.indexOf(':'),field=cut<0?token:token.slice(0,cut),arg=cut<0?'':token.slice(cut+1);
  if(field==='utc'||field==='start')return formatUtc(s,arg);
  if(field==='utcend'||field==='end')return formatUtc(e,arg);
  if(field==='duration')return String(dur);
  if(field==='lutc'||field==='now'||field==='timestamp')return formatUtc(nowSec,arg);
  if(field==='Y'||field==='m'||field==='d'||field==='H'||field==='M'||field==='S')return formatUtc(s,field);
  if(field==='Yend'||field==='mend'||field==='dend'||field==='Hend'||field==='Mend'||field==='Send')return formatUtc(e,field[0]);
  return '';
 });
 if(!replaced||!body)return '';
 if(catchup.append){
  const suffix=baseUrl.includes('?')&&body.startsWith('?')?'&'+body.slice(1):body;
  return http(baseUrl+suffix);
 }
 return http(body,baseUrl);
}
function comma(line){let quote='';for(let i=0;i<line.length;i++){const c=line[i];if(c==='"'||c==="'")quote=quote===c?'':quote||c;if(c===','&&!quote)return i;}return -1;}
function m3u(raw,base='',xtream=false){
 const lines=text(raw).split(/\r?\n/).map(v=>v.trim());if(!lines[0].startsWith('#EXTM3U'))fail('INVALID_RESPONSE','不是有效的 M3U 频道订阅');if(lines.some(v=>/^#EXT-X-/i.test(v)))fail('INVALID_RESPONSE','这是 HLS 播放清单，不是 M3U 频道订阅');
 const headerAttrs=parseAttrs(lines[0]);
 let epgUrl='';
 const rawTvg=headerAttrs['x-tvg-url']||headerAttrs['url-tvg']||'';
 for(const candidate of rawTvg.split(',')){const resolved=http(candidate,base);if(resolved){epgUrl=resolved;break;}}
 const headerCatchup={mode:headerAttrs['catchup']||'',source:headerAttrs['catchup-source']||'',days:headerAttrs['catchup-days']||headerAttrs['tvg-rec']||'',correction:headerAttrs['catchup-correction']};
 const channels=new Map();let attrs={},name='',group='',headers={},title='',skipped=0,declared=0;
 for(const line of lines.slice(1)){
  if(/^#PLAYLIST:/i.test(line)){title=line.slice(line.indexOf(':')+1).trim();continue;}
  if(/^#EXTINF:/i.test(line)){if(++declared>10000)fail('INVALID_RESPONSE','M3U 最多支持 10000 条线路');const cut=comma(line),head=cut<0?line:line.slice(0,cut);attrs=parseAttrs(head);name=(cut<0?attrs['tvg-name']||'':line.slice(cut+1)).trim();group=attrs['group-title']||'';headers={};continue;}
  if(/^#EXTGRP:/i.test(line)){group=line.slice(line.indexOf(':')+1).trim();continue;}
  if(/^#EXTVLCOPT:/i.test(line)){const part=line.slice(line.indexOf(':')+1),cut=part.indexOf('=');if(cut>=0){const key=part.slice(0,cut).toLowerCase(),value=part.slice(cut+1).trim();if(key==='http-user-agent')headers['User-Agent']=value;if(key==='http-referrer'||key==='http-referer')headers.Referer=value;}continue;}
  if(/^#EXTHTTP:/i.test(line)){try{Object.assign(headers,cleanHeaders(JSON.parse(line.slice(line.indexOf(':')+1))));}catch(_){}continue;}
  if(!line||line.startsWith('#'))continue;
  const split=line.indexOf('|'),url=http(split<0?line:line.slice(0,split),base);
  if(!url||!name){skipped++;name='';attrs={};headers={};group='';continue;}
  if(split>=0)for(const pair of line.slice(split+1).split('&')){const cut=pair.indexOf('=');if(cut<=0)continue;const key=pair.slice(0,cut);try{headers[key]=decodeURIComponent(pair.slice(cut+1).replace(/\+/g,' '));}catch(_){}}
  const xtreamStream=xtream ? /^([1-9][0-9]{0,17})\.(m3u8|ts)$/.exec(attrs['webox-xtream-stream']||'') : null;
  if(xtream&&!xtreamStream){skipped++;name='';attrs={};headers={};group='';continue;}
  const category=(group||'其他频道').slice(0,240);
  const id=hash(xtream&&!attrs['webox-legacy-title']?'xtream:'+xtreamStream[1]:category+':'+(attrs['tvg-id']||'')+':'+name).slice(0,24);
  const old=channels.get(id),clean=cleanHeaders(headers),catchup=parseCatchup(attrs,headerCatchup);
  const archiveDays=xtream ? Math.min(30,Math.max(0,Number(attrs['webox-archive-days'])||0)) : (catchup?.days||0);
  const epgName=String(attrs['tvg-name']||attrs['tvg-id']||'').trim().slice(0,240);
  const stream={name:(attrs['source-name']||'线路 '+((old?.streams.length||0)+1)).slice(0,240),url,headers:clean,catchup,xtreamStream:xtreamStream?.[0],archiveDays};
  const signature=JSON.stringify(Object.keys(clean).sort().map(k=>[k.toLowerCase(),clean[k]]));stream.signature=signature;
  if(!old)channels.set(id,{id,title:name.slice(0,240),group:category,logo:http(attrs['tvg-logo'],base),epgName,catchupDays:archiveDays,streams:[stream]});
  else{if(!old.epgName&&epgName)old.epgName=epgName;if(archiveDays>old.catchupDays)old.catchupDays=archiveDays;if(!old.streams.some(s=>s.url===url&&s.signature===signature))old.streams.push(stream);}
  name='';attrs={};headers={};group='';
 }
 if(!channels.size)fail('INVALID_RESPONSE','没有可播放的 HTTP/HTTPS 频道');
 const list=[...channels.values()],catchupDays=list.reduce((m,c)=>Math.max(m,c.catchupDays||0),0);
 return {channels:list,title:title.slice(0,80),skipped,groups:[...new Set(list.map(v=>v.group))].slice(0,100),epgUrl,catchupDays};
}
function payload(raw){const value=text(raw);if(value.startsWith('{')){let result;try{result=JSON.parse(value);}catch(_){fail('INVALID_RESPONSE','VOD JSON 无效');}if(!result||!Array.isArray(result.list)&&!Array.isArray(result.class))fail('INVALID_RESPONSE','不是标准 VOD JSON 响应');return result;}
 if(!value.startsWith('<')||/<!\s*(DOCTYPE|ENTITY)\b/i.test(value))fail('INVALID_RESPONSE','VOD XML 无效或包含禁止的实体声明');
 const $=Widget.html.load(value,{xmlMode:true,decodeEntities:true}),list=$('list').first(),scalar=(node,key)=>$(node).find(key).first().text().trim();
 if(!list.length&&!$('class').length)fail('INVALID_RESPONSE','不是标准 VOD XML 响应');
 const movies=$('list video').toArray().map(node=>{const dd=$(node).find('dl dd').toArray();return {vod_id:scalar(node,'id'),vod_name:scalar(node,'name'),vod_pic:scalar(node,'pic'),vod_remarks:scalar(node,'note'),vod_content:scalar(node,'des'),vod_play_from:dd.map(v=>$(v).attr('flag')||'默认线路').join('$$$'),vod_play_url:dd.map(v=>$(v).text().trim()).join('$$$')};});
 return {code:1,page:list.attr('page'),pagecount:list.attr('pagecount'),limit:list.attr('pagesize'),total:list.attr('recordcount'),class:$('class ty').toArray().map(node=>({type_id:$(node).attr('id'),type_name:$(node).text().trim()})),list:movies};
}
function fields(endpointRequired){return [{key:'endpoint',label:'订阅 / 接口地址',type:'secret',required:endpointRequired,maxLength:8192,help:'配置地址保存在 Keychain；频道文档属于私有数据，不参与普通备份。'},{key:'userAgent',label:'自定义 User-Agent',type:'text',default:'',maxLength:1024},{key:'referer',label:'自定义 Referer',type:'secret',maxLength:4096}];}
function globalHeaders(ctx){const h={};if(ctx.settings.userAgent)h['User-Agent']=ctx.settings.userAgent;if(ctx.settings.referer)h.Referer=ctx.settings.referer;return cleanHeaders(h);}
function headers(ctx,local){return cleanHeaders(Object.assign({},local||{},globalHeaders(ctx)));}
function page(items,cursor,size=100){const start=cursor===null?0:Number(cursor);if(!Number.isSafeInteger(start)||start<0||start>items.length)fail('INVALID_RESPONSE','分页游标无效');return {items:items.slice(start,start+size),nextCursor:start+size<items.length?String(start+size):null};}
function m3uSource(options){
 let memo=null,signature='';
 const xtream=options.xtream===true,declaredEpg=http(options.epgUrl||'');
 const declaredCatchupDays=Math.min(30,Math.max(0,Number.isInteger(options.catchupDays)?options.catchupDays:0));
 const m3uFields=fields(xtream).concat([{key:'epgUrl',label:'自定义 EPG 节目单地址',type:'url',default:'',help:'留空时使用订阅提供的节目单。'}]);
 if(xtream)m3uFields.push(
  {key:'xtreamUser',label:'Xtream 用户名',type:'secret',required:true,maxLength:256},
  {key:'xtreamPassword',label:'Xtream 密码',type:'secret',required:true,maxLength:256}
 );
 async function catalog(ctx){
  ctx.signal.throwIfAborted();
  let saved=await ctx.store.get(DOC),endpoint=ctx.settings.endpoint||'';
  if(!xtream&&endpoint&&saved?.endpointHash!==hash(endpoint)){
   const r=await ctx.http.get(endpoint,{headers:globalHeaders(ctx),responseType:'text'});
   if(r.status<200||r.status>=300)fail('NETWORK','M3U 服务响应异常（HTTP '+r.status+'）');
   m3u(r.data,r.url);
   saved={text:r.data,base:r.url.split('?')[0].split('#')[0],endpointHash:hash(endpoint)};
   await ctx.store.set(DOC,saved);
  }
  if(!saved?.text)fail('CONFIGURATION','请填写订阅地址或重新导入频道');
  const key=hash(saved.text)+':'+saved.base;
  if(key!==signature){memo=m3u(saved.text,saved.base,xtream);signature=key;}
  return memo;
 }
 function card(c){
  return {id:c.id,title:c.title,kind:'live',poster:c.logo,subtitle:c.group,liveGroup:c.group,
   ...(c.epgName?{epgName:c.epgName}:{}),catchupDays:Math.min(c.catchupDays,declaredCatchupDays)};
 }
 async function rows(ctx,req,query=''){
  const cat=await catalog(ctx),group=req.filters?.group||'';
  return page(cat.channels.filter(c=>(!group||c.group===group)&&(!query||c.title.toLowerCase().includes(query.toLowerCase()))).map(card),req.cursor);
 }
 function xtreamURL(ctx,stream,req,replay){
  const {endpoint,xtreamUser,xtreamPassword}=ctx.settings;
  if(!endpoint||!xtreamUser||!xtreamPassword||!stream.xtreamStream)fail('CONFIGURATION','请填写 Xtream 服务器和账号');
  const path=encodeURIComponent(xtreamUser)+'/'+encodeURIComponent(xtreamPassword)+'/';
  if(!replay)return http('live/'+path+stream.xtreamStream,endpoint);
  if(!stream.archiveDays||Math.floor(Date.now()/1000)-req.startTime>stream.archiveDays*86400)return '';
  const date=Widget.callSync('xtream.date',{seconds:req.startTime,zone:options.xtreamZone});
  if(!date)return '';
  const minutes=Math.max(1,Math.floor((req.endTime-req.startTime)/60));
  return http('timeshift/'+path+minutes+'/'+date+'/'+stream.xtreamStream,endpoint);
 }
 return {
  api:'1.3',category:'live',id:options.id,name:options.name,version:'1.0.0',allowHttp:true,requires:['crypto'],
  live:{...(declaredEpg?{epgUrl:declaredEpg}:{}),epgSetting:'epgUrl',catchupDays:declaredCatchupDays},settings:{fields:m3uFields},
  filters:async ctx=>{
   const cat=await catalog(ctx);
   return [{key:'group',label:'频道分类',type:'select',default:'',options:[{label:'全部频道',value:''},...cat.groups.map(v=>({label:v.slice(0,80),value:v}))]}];
  },
  list:(ctx,req)=>rows(ctx,req),search:(ctx,req)=>rows(ctx,req,req.query),
  detail:async(ctx,req)=>{
   const c=(await catalog(ctx)).channels.find(c=>c.id===req.id);
   if(!c)fail('NOT_FOUND','频道已被订阅移除');
   return {...card(c),summary:c.group,groups:[{id:'live',name:'直播',episodes:[{id:'live',name:c.title}]}]};
  },
  play:async(ctx,req)=>{
   const c=(await catalog(ctx)).channels.find(c=>c.id===req.contentId);
   if(!c||req.groupId!=='live'||req.episodeId!=='live')fail('NOT_FOUND','频道或线路已变化');
   const replay=req.startTime!=null&&req.endTime!=null;
   const sources=c.streams.flatMap((s,i)=>{
    const url=xtream?xtreamURL(ctx,s,req,replay):replay?resolveCatchupUrl(s.url,s.catchup,req.startTime,req.endTime):s.url;
    if(!url)return [];
    return [{id:(replay?'catchup-':'route-')+i,name:(s.name+(replay?' · 回看':'')).slice(0,240),url,headers:headers(ctx,s.headers)}];
   });
   if(!sources.length)fail('NOT_FOUND',replay?'该频道未提供可用回看地址':'该频道暂无可用线路');
   return {sources};
  }
 };
}
function metadata(row,base){
 const parts=[row.vod_year,row.vod_area,row.vod_remarks].map(v=>String(v??'').trim()).filter(Boolean);
 const douban=Number(row.vod_douban_score),score=douban>0&&douban<=10?douban:Number(row.vod_score);
 return {poster:http(row.vod_pic,base),backdrop:http(row.vod_pic_slide,base),subtitle:[...new Set(parts)].join(' · ').slice(0,1024),
 ...(Number.isFinite(score)&&score>0&&score<=10?{rating:{value:score,scale:10,label:douban>0&&douban<=10?'豆瓣':'采集站'}}:{})};
}
function movie(row,base){const flags=String(row.vod_play_from||'默认线路').split('$$$'),sources=String(row.vod_play_url||'').split('$$$');const used=new Map();return {id:row.vod_id==null?'':String(row.vod_id),title:String(row.vod_name||'').trim().slice(0,240),...metadata(row,base),summary:String(row.vod_content||row.vod_blurb||'').replace(/<[^>]*>/g,'').slice(0,65536),groups:sources.map((line,index)=>{const name=(flags[index]||'默认线路').slice(0,240),count=(used.get(name)||0)+1;used.set(name,count);const names=new Map();return {id:hash(name+':'+count).slice(0,24),name,episodes:line.split('#').map((entry,i)=>{const cut=entry.indexOf('$'),label=(cut<0?'正片':entry.slice(0,cut)).trim().slice(0,240)||'第 '+(i+1)+' 集',url=http(cut<0?entry:entry.slice(cut+1),base),number=(names.get(label)||0)+1;names.set(label,number);return {id:hash(label+':'+number).slice(0,24),name:label,url};}).filter(e=>e.url)};}).filter(g=>g.episodes.length)};}
function vodSource(options){const pageSigns=new Map();
 async function request(ctx,query){const endpoint=http(ctx.settings.endpoint);if(!endpoint)fail('CONFIGURATION','请填写有效的 VOD HTTP/HTTPS 接口');const r=await ctx.http.get(endpoint,{query,headers:globalHeaders(ctx),responseType:'text'});if(r.status<200||r.status>=300)fail('NETWORK','VOD 服务响应异常（HTTP '+r.status+'）');const p=payload(r.data);if(p.code!=null&&![1,200].includes(Number(p.code)))fail('INVALID_RESPONSE','VOD 服务未能完成请求');return {data:p,base:r.url};}
 async function listing(ctx,req,keyword=''){const number=req.cursor===null?1:Number(req.cursor);if(!Number.isSafeInteger(number)||number<1||number>10000)fail('INVALID_RESPONSE','VOD 分页游标无效');const query={ac:'detail',pg:number};if(req.filters?.category)query.t=req.filters.category;if(keyword)query.wd=keyword;const {data:p,base}=await request(ctx,query);if(p.page!=null&&Number(p.page)!==number)fail('INVALID_RESPONSE','VOD 服务没有返回请求的页码');const seen=new Set(),rows=(Array.isArray(p.list)?p.list:[]).filter(v=>v && v.vod_id!=null && String(v.vod_id).trim() && String(v.vod_id).length<=1024 && typeof v.vod_name==='string' && v.vod_name.trim());const items=[];seen.clear();for(const row of rows){const id=String(row.vod_id);if(seen.has(id))continue;seen.add(id);items.push({id,title:String(row.vod_name||'').trim().slice(0,240),kind:'unknown',...metadata(row,base)});}const key=JSON.stringify([req.filters?.category||'',keyword]),sign=items.map(v=>v.id).join('|');if(number>1&&items.length&&pageSigns.get(key)?.number!==number&&pageSigns.get(key)?.sign===sign)fail('INVALID_RESPONSE','VOD 服务重复返回上一页');pageSigns.set(key,{sign,number});const pages=Number(p.pagecount),limit=Number(p.limit)||20;return {items,nextCursor:Number.isFinite(pages)&&pages>=1?(number<pages?String(number+1):null):items.length>=limit?String(number+1):null};}
 async function detail(ctx,id){const {data,base}=await request(ctx,{ac:'detail',ids:id});const row=(data.list||[]).find(v=>String(v.vod_id)===String(id));if(!row)fail('NOT_FOUND','VOD 服务没有返回对应影片');return movie(row,base);}
 return {api:'1.1',id:options.id,name:options.name,version:'1.0.0',allowHttp:true,requires:['html','crypto'],settings:{fields:fields(true)},filters:async ctx=>{const {data}=await request(ctx,{ac:'list'});const classes=(data.class||[]).filter(c=>c && c.type_id!=null && String(c.type_id).trim() && String(c.type_id).length<=1024 && typeof c.type_name==='string' && c.type_name.trim()).slice(0,100),seen=new Set();const options=[{label:'最近更新',value:''}];for(const c of classes){const id=String(c.type_id);if(id&&!seen.has(id)){seen.add(id);options.push({label:c.type_name.trim().slice(0,80),value:id});}}if(options.length===1)fail('INVALID_RESPONSE','VOD 接口没有返回分类');return [{key:'category',label:'分类',type:'select',default:'',options}];},list:(ctx,req)=>listing(ctx,req),search:(ctx,req)=>listing(ctx,req,req.query),detail:async(ctx,req)=>{const m=await detail(ctx,req.id);return {id:m.id,title:m.title,kind:'unknown',poster:m.poster,backdrop:m.backdrop,subtitle:m.subtitle,...(m.rating?{rating:m.rating}:{}),summary:m.summary,groups:m.groups.map(g=>({id:g.id,name:g.name,episodes:g.episodes.map(e=>({id:e.id,name:e.name}))}))};},play:async(ctx,req)=>{const m=await detail(ctx,req.contentId),group=m.groups.find(g=>g.id===req.groupId),episode=group?.episodes.find(e=>e.id===req.episodeId);if(!episode)fail('NOT_FOUND','VOD 选集已变化');if(/\.(?:html?)(?:[?#]|$)/i.test(episode.url))fail('UNSUPPORTED','该 VOD 线路返回网页，需要网页解析能力');return {sources:[{id:'main',name:group.name,url:episode.url,headers:globalHeaders(ctx)}]};}};
}
g.__wbCreateAdapter=options=>options.kind==='m3u'?m3uSource(options):options.kind==='vod'?vodSource(options):fail('UNSUPPORTED','来源类型不受支持');
g.__wbAdapterProbe=(kind,raw,base='',xtream=false)=>{if(kind==='m3u'){const p=m3u(raw,base,xtream);return JSON.stringify({title:p.title,count:p.channels.length,skipped:p.skipped,groups:p.groups,epgUrl:p.epgUrl,catchupDays:p.catchupDays});}const p=payload(raw);return JSON.stringify({classes:(p.class||[]).length,items:(p.list||[]).length});};
})(globalThis);
