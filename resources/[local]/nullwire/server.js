const catalog=new Map(Object.entries(JSON.parse(LoadResourceFile(GetCurrentResourceName(),'items.json'))))
const sessions=new Set(), attempts=new Map(), lastPost=new Map()
const reply=(id,type,value)=>emitNet('nullwire:reply',id,type,value)
const posts=JSON.parse(GetResourceKvpString('board_v1')||'[]')
const intel = [
  ["Vinewood Vault","Crew: 4 | Difficulty: Expert\nRequired RP items: Gold pass, signal tablet\nPuzzle: Match four illuminated symbols.\nReward: Sealed city bonds."],
  ["Midnight Freight","Crew: 2–3 | Difficulty: Intermediate\nRequired RP items: Freight token, scanner\nPuzzle: Sequence the colored containers.\nReward: Import crates."],
  ["Diamond Showcase","Crew: 2 | Difficulty: Starter\nRequired RP item: Gallery pass\nPuzzle: Repeat the gemstone light pattern.\nReward: Uncut gems."]
]

const names=JSON.parse(GetResourceKvpString('market_names')||'{}')
const publicChat=JSON.parse(GetResourceKvpString('public_chat')||'[]')
publicChat.forEach((r,i)=>{if(!r[3])r[3]='old-'+r[2]+'-'+i})
SetResourceKvp('public_chat',JSON.stringify(publicChat))
const canDelete=id=>['admin','god','command.nullwiredelete','nullwire.delete'].some(ace=>IsPlayerAceAllowed(String(id),ace))
const canIntel=id=>['admin','god','command.nullwireintel','nullwire.intel'].some(ace=>IsPlayerAceAllowed(String(id),ace))
const profiles=new Map(),cool=new Map()
// Admin audit trail is server-owned; never sent with ordinary login/board data.
const canAudit=id=>['admin','god','command.nullwirelogs','nullwire.logs'].some(ace=>IsPlayerAceAllowed(String(id),ace))
const auditKey='nullwire_audit_v1',auditLimit=250,auditRequests=new Map()
let auditEntries=[],auditStorageReady=true
const auditCharacterCache=new Map()
function auditCharacter(id,action){
 try{
   const data=global.exports['qb-core'].GetPlayer(Number(id))?.PlayerData?.charinfo
   if(data){
     const first=typeof data.firstname==='string'?data.firstname.trim():''
     const last=typeof data.lastname==='string'?data.lastname.trim():''
     const name=[first,last].filter(Boolean).join(' ').slice(0,64)
     if(name){auditCharacterCache.set(id,name);return name}
   }
 }catch(e){}
 return action==='Disconnected'?auditCharacterCache.get(id)||'':''
}
try{
 const saved=JSON.parse(GetResourceKvpString(auditKey)||'[]')
 if(!Array.isArray(saved)||saved.some(v=>!v||!Number.isFinite(v.time)||typeof v.action!=='string'||typeof v.group!=='string'||typeof v.alias!=='string'||typeof v.player!=='string'||typeof v.detail!=='string'||typeof v.session!=='string'))throw Error('Invalid audit data')
 auditEntries=saved.slice(0,auditLimit)
}catch(e){auditStorageReady=false;console.error('[NULLWIRE] Audit storage unreadable; using temporary memory only.',e)}
function auditRecord(id,group,action,detail,aliasOverride){
 try{
   const user=profiles.get(id)||GetPlayerIdentifierByType(String(id),'license')
   const player=auditCharacter(id,action)
   auditEntries.unshift({time:Date.now(),group,action,alias:String(aliasOverride||names[user]||'Unassigned').slice(0,32),player:player||'Character unavailable',nameType:player?'character':'unavailable',session:String(id).slice(0,16),detail:String(detail||'').slice(0,300)})
   auditEntries.length=Math.min(auditEntries.length,auditLimit)
   if(auditStorageReady)try{SetResourceKvp(auditKey,JSON.stringify(auditEntries))}catch(e){auditStorageReady=false;console.error('[NULLWIRE] Audit storage failed; recent entries are temporary.',e)}
 }catch(e){console.error('[NULLWIRE] Could not record audit event',e)}
}
onNet('nullwire:auditRequest',()=>{
 const id=global.source
 if(!sessions.has(id)||!profiles.has(id)||!canAudit(id))return reply(id,'auditData',JSON.stringify({allowed:false,entries:[]}))
 const now=Date.now()
 if((auditRequests.get(id)||0)>now)return
 auditRequests.set(id,now+1000)
 reply(id,'auditData',JSON.stringify({allowed:true,entries:auditEntries.map(v=>v.nameType==='character'||v.nameType==='unavailable'?v:{...v,player:'Character not recorded',nameType:'legacy'}),persistent:auditStorageReady,limit:auditLimit,updated:now}))
})
const owners=JSON.parse(GetResourceKvpString('market_owners')||'{}')
const chats=JSON.parse(GetResourceKvpString('market_threads')||'[]')
const price=5
const retired=JSON.parse(GetResourceKvpString('nw_retired')||'{}')
const taken=new Set([...Object.values(names),...Object.keys(retired)])
function assign(user){
 let n=1000+Math.floor(Math.random()*9000)
 while(taken.has('Anonymous'+n))n++
 names[user]='Anonymous'+n
 taken.add(names[user])
}
if(!GetResourceKvpString('nw_auto_v1')){
 const change=new Map()
 for(const [user,old] of Object.entries(names)){assign(user);change.set(old,names[user])}
 for(const row of publicChat)for(const part of [row,row[4]])if(part&&change.has(part[0]))part[0]=change.get(part[0])
 for(const row of posts)if(row[0]===1&&change.has(row[2].slice(1)))row[2]='@'+change.get(row[2].slice(1))
 SetResourceKvp('public_chat',JSON.stringify(publicChat))
 SetResourceKvp('board_v1',JSON.stringify(posts))
 SetResourceKvp('market_names',JSON.stringify(names))
 SetResourceKvp('nw_auto_v1','1')
}
const heistKey='heist_intel_v1'
const difficulties=['Starter','Intermediate','Expert']
function sampleHeist(title,body,i){
 const lines=body.split('\n')
 return {id:'intel-'+i,revision:1,title,
   crew:lines[0].match(/Crew: (.*) \|/)?.[1]||'',
   difficulty:lines[0].match(/Difficulty: (.*)/)?.[1]||'Starter',
   requirements:lines[1]?.replace(/^Required RP items?: /,'')||'',
   briefing:lines[2]?.replace(/^Puzzle: /,'')||'',
   reward:lines[3]?.replace(/^Reward: /,'')||'',notes:''}
}
let heists=intel.map(([title,body],i)=>sampleHeist(title,body,i))
let heistStorageReady=true
const heistStored=GetResourceKvpString(heistKey)
if(heistStored){
 try{
   const parsed=JSON.parse(heistStored)
   if(!Array.isArray(parsed)||parsed.some(v=>!v||typeof v.id!=='string'||typeof v.title!=='string'||!Number.isSafeInteger(v.revision)))throw Error('Invalid heist data')
   heists=parsed
 }catch(e){
   heistStorageReady=false
   console.error('[NULLWIRE] Invalid saved heist intel. Admin editing disabled until storage is repaired.',e)
 }
}
function heistRows(){
 return heists.map(v=>{
   const body=['Crew: '+(v.crew||'Not specified')+' | Difficulty: '+v.difficulty,
     v.requirements?'Required items: '+v.requirements:'',
     'Briefing: '+v.briefing,
     v.reward?'Reward: '+v.reward:'',
     v.notes?'Notes: '+v.notes:''].filter(Boolean).join('\n')
   return [5,v.title,'@network',body,false,v.id,'','','',v]
 })
}
function syncHeists(actor,operation,id){
 for(const p of sessions)reply(p,'intelSync',JSON.stringify({rows:heistRows(),actor:p===actor,operation,id}))
}
function persistHeists(next){
 if(!heistStorageReady)throw Error('Heist storage is unavailable')
 SetResourceKvp(heistKey,JSON.stringify(next))
 heists=next
}
function authorizeIntel(id){
 if(!sessions.has(id)||!profiles.has(id))return false
 if(!canIntel(id)){reply(id,'error','Administrator permission required.');return false}
 if(!heistStorageReady){reply(id,'error','Heist storage is unavailable. Contact the server owner.');return false}
 return true
}
function validateBriefing(raw){
 if(!raw||typeof raw!=='object'||Array.isArray(raw))return null
 const fields={title:80,crew:40,requirements:400,briefing:1800,reward:250,notes:600},out={}
 for(const [field,limit] of Object.entries(fields)){
   if(typeof raw[field]!=='string'||raw[field].length>limit)return null
   out[field]=raw[field].trim()
 }
 if(!out.title||!out.briefing||/[\r\n|]/.test(out.crew)||/[\r\n]/.test(out.title)||!difficulties.includes(raw.difficulty))return null
 out.difficulty=raw.difficulty
 return out
}
onNet('nullwire:intelSave',payload=>{
 const id=global.source
 if(!authorizeIntel(id))return
 if(typeof payload!=='string'||payload.length>20000)return reply(id,'error','Invalid briefing.')
 let raw
 try{raw=JSON.parse(payload)}catch{return reply(id,'error','Invalid briefing.')}
 const values=validateBriefing(raw)
 if(!values||typeof raw.id!=='string'||raw.id.length>96)return reply(id,'error','Enter a heist name, briefing and valid difficulty. Check field lengths.')
 let next=heists.slice(),saved
 if(raw.id){
   const index=heists.findIndex(v=>v.id===raw.id)
   if(index<0||heists[index].revision!==raw.revision)return reply(id,'error','This briefing has changed. Close and reopen it.')
   saved={...values,id:raw.id,revision:heists[index].revision+1}
   next[index]=saved
 }else{
   if(heists.length>=100)return reply(id,'error','Up to 100 heist briefings can be saved. Remove an old one first.')
   saved={...values,id:'intel-'+Date.now()+'-'+Math.random().toString(36).slice(2),revision:1}
   next.unshift(saved)
 }
 try{persistHeists(next)}catch(e){console.error('[NULLWIRE] Could not save heist intel',e);return reply(id,'error','Could not save briefing. Try again later.')}
 console.log('[NULLWIRE] Admin '+id+' '+(raw.id?'updated':'created')+' heist '+saved.id)
 auditRecord(id,'Heist intel',raw.id?'Intel edited':'Intel added',saved.title)
 syncHeists(id,'saved',saved.id)
})
onNet('nullwire:intelRemove',(entryId,revision)=>{
 const id=global.source
 if(!authorizeIntel(id))return
 if(typeof entryId!=='string'||entryId.length>96)return
 const found=heists.find(v=>v.id===entryId)
 if(!found||found.revision!==revision)return reply(id,'error','This briefing has changed. Close and reopen it.')
 try{persistHeists(heists.filter(v=>v.id!==entryId))}catch(e){console.error('[NULLWIRE] Could not remove heist intel',e);return reply(id,'error','Could not remove briefing.')}
 console.log('[NULLWIRE] Admin '+id+' removed heist '+entryId)
 auditRecord(id,'Heist intel','Intel deleted',found.title)
 syncHeists(id,'removed',entryId)
})

function boardFeed(id){
 return heistRows().concat(posts.map(v=>[...v.slice(0,6),v[0]===1&&owners[v[5]]?(owners[v[5]]===profiles.get(id)?'mine':'contact'):'',v[6]||'',v[7]||'']))
}
function inbox(id,ack=''){
 const me=profiles.get(id)
 if(!me)return
 const list=chats.filter(t=>t.buyer===me||t.seller===me).map(t=>({
   id:t.id,listing:t.listing,title:t.title,role:((t.buyer===me)!==!!t.wanted?'Seller':'Buyer')+' @'+(names[t.buyer===me?t.seller:t.buyer]||'anonymous'),
   lines:t.lines.map(([buyer,text,time])=>[buyer===(t.buyer===me),text,time])
 }))
 reply(id,'inbox',JSON.stringify({list,ack}))
}
const key=GetConvar('nullwire_password','')
if(!key) console.warn('NULLWIRE locked. Set nullwire_password in server.cfg and restart the resource.')
onNet('nullwire:login',password=>{
  const id=global.source, now=Date.now()
  if((attempts.get(id)||0)>now)return reply(id,'error','Wait two seconds before trying again.')
  attempts.set(id,now+2000)
  if(!key||password!==key){if(key)auditRecord(id,'Access','Access denied','Incorrect password attempt');return reply(id,'error',key?'Access denied.':'Network offline. Contact the city admin.')}
  const license=GetPlayerIdentifierByType(String(id),'license')
  if(!license)return reply(id,'error','FiveM license unavailable. Reconnect and try again.')
  if(!names[license]){assign(license);SetResourceKvp('market_names',JSON.stringify(names))}
  profiles.set(id,license)
  reply(id,'identity',JSON.stringify({price,catalog:[...catalog],intelAdmin:canIntel(id),moderate:canDelete(id),auditAdmin:canAudit(id),storeAdmin:canStore(id),name:names[license]||'',lines:publicChat}))
  attempts.delete(id);if(!sessions.has(id))auditRecord(id,'Access','Signed in','NULLWIRE session opened');sessions.add(id)
  reply(id,'board',boardFeed(id));inbox(id)
})
onNet('nullwire:logout',()=>{const id=global.source;if(sessions.has(id))auditRecord(id,'Access','Signed out','NULLWIRE session ended');sessions.delete(id);profiles.delete(id);auditRequests.delete(id);auditCharacterCache.delete(id)})
on('playerDropped',()=>{
  const id=global.source
  if(sessions.has(id))auditRecord(id,'Access','Disconnected','Player left the city');profiles.delete(id);cool.delete(id);sessions.delete(id);attempts.delete(id);lastPost.delete(id);auditRequests.delete(id);auditCharacterCache.delete(id)
})
onNet('nullwire:publish',(board,title,body,item)=>{
  const id=global.source,now=Date.now()
  if(!sessions.has(id))return
  if(board===1){
    if(!catalog.has(item))return reply(id,'error','Choose an item from the market list.')
    title=catalog.get(item)
    if(typeof body==='string'&&!body.trim())body='Looking for '+title
  }
  if(![1,2,3].includes(board)||typeof title!=='string'||typeof body!=='string'||title.length>48||body.length>600||!title.trim()||!body.trim())return reply(id,'error','Enter a subject and a message.')
  if((lastPost.get(id)||0)>now)return reply(id,'error','Wait 15 seconds between posts.')
  lastPost.set(id,now+15000)
  posts.unshift([board,title.trim(),board===1&&names[profiles.get(id)]?'@'+names[profiles.get(id)]:'@anonymous',body.trim(),false,String(now)+'-'+Math.random().toString(36).slice(2),board===1?'wanted':'',board===1?item:''])
  posts.length=Math.min(posts.length,100)
  if(board===1)owners[posts[0][5]]=profiles.get(id)
  for(const k of Object.keys(owners))if(!posts.some(v=>v[5]===k))delete owners[k]
  SetResourceKvp('market_owners',JSON.stringify(owners))
  SetResourceKvp('board_v1',JSON.stringify(posts))
  auditRecord(id,board===1?'Market':'Boards',board===1?'Item requested':'Post published',title.trim())
  for(const player of sessions)reply(player,player===id?'posted':'board',boardFeed(player))
})
onNet('nullwire:message',(listing,thread,text)=>{
 const id=global.source,me=profiles.get(id),now=Date.now()
 if(!sessions.has(id)||!me)return
 const fail=reason=>reply(id,'error',reason)
 if(typeof text!=='string'||!text.trim()||text.length>300)return fail('Enter a message of up to 300 characters.')
 if(now<(cool.get(id)||0))return fail('Wait a second before sending again.')
 let t
 if(thread){
   t=chats.find(c=>c.id===thread&&(c.buyer===me||c.seller===me))
   if(!t)return fail('Conversation unavailable.')
 }else{
   const v=posts.find(x=>x[0]===1&&x[5]===listing)
   if(!v||!owners[listing]||owners[listing]===me)return fail('Listing unavailable.')
   t=chats.find(c=>c.listing===listing&&c.buyer===me)
   if(!t)t={listing,id:now+'-'+Math.random().toString(36).slice(2),wanted:v[6]==='wanted',seller:owners[listing],buyer:me,title:v[1],lines:[]}
 }
 cool.set(id,now+1000)
 t.lines.push([me===t.buyer,text.trim(),now])
 if(t.lines.length>40)t.lines.shift()
 const i=chats.indexOf(t)
 if(i>=0)chats.splice(i,1)
 chats.unshift(t)
 if(chats.length>100)chats.pop()
 SetResourceKvp('market_threads',JSON.stringify(chats))
 auditRecord(id,'Market','Private message sent','Listing: '+t.title+' (message content not recorded)')
 for(const [p,user] of profiles)if(user===t.seller||user===t.buyer)inbox(p,p===id?t.id:'')
})

function chargeMarked(id) {
 const inventory=global.exports['qb-inventory']
 const read=()=>{
   const rows=inventory.GetItemsByName(Number(id),'markedbills')
   if(rows==null)throw Error('Inventory unavailable')
   return Object.values(rows).filter(x=>x&&x.name==='markedbills'&&Number.isSafeInteger(x.amount)&&x.amount>0&&Number.isInteger(x.slot)&&x.slot>0).sort((a,b)=>a.slot-b.slot)
 }
 const count=rows=>rows.reduce((n,x)=>n+x.amount,0)
 const rows=read(),before=count(rows)
 if(before<5)return 'funds'
 let remaining=5
 const removed=[]
 try{
   for(const item of rows){
     const amount=Math.min(remaining,item.amount)
     if(!inventory.RemoveItem(Number(id),'markedbills',amount,item.slot,'nullwire-alias'))throw Error('Removal declined at slot '+item.slot)
     removed.push({slot:item.slot,amount,info:item.info||{}})
     remaining-=amount
     if(!remaining)break
   }
   if(remaining||count(read())!==before-5)throw Error('Inventory balance mismatch')
 }catch(err){
   for(const item of removed.reverse()){
     try{
       if(!inventory.AddItem(Number(id),'markedbills',item.amount,false,item.info,'nullwire-refund'))throw Error('Refund declined')
     }catch(e){console.error('[NULLWIRE] Manual refund needed for player '+id+' amount '+item.amount,e)}
   }
   throw err
 }
 console.log('[NULLWIRE] Player '+id+' paid 5 markedbills for alias change')
 return 'paid'
}

const busy=new Set()
onNet('nullwire:alias',(current,confirmedPrice)=>{
 const id=global.source,user=profiles.get(id)
 if(!sessions.has(id)||!user||busy.has(user))return
 if(current!==names[user]||confirmedPrice!==price)return reply(id,'error','Alias or price changed. Reopen NULLWIRE.')
 busy.add(user)
 try{
   let result
   try{result=chargeMarked(id)}
   catch(e){console.error('[NULLWIRE] Payment error',e);result='offline'}
   if(result!=='paid')return reply(id,'error',result==='funds'?'Not enough Marked Money. You need 5 markedbills items.':'Inventory payment could not be confirmed. Check your marked bills before retrying.')
   retired[current]=user;assign(user)
   SetResourceKvp('nw_retired',JSON.stringify(retired))
   SetResourceKvp('market_names',JSON.stringify(names))
   auditRecord(id,'Aliases','Alias changed',current+' → '+names[user]+' / paid 5 markedbills')
   for(const [p,u] of profiles){
     if(u===user)reply(p,'renamed',names[user])
     if(chats.some(t=>[t.buyer,t.seller].includes(user)&&[t.buyer,t.seller].includes(u)))inbox(p)
   }
   emitNet('qb-inventory:client:updateInventory',id)
 }finally{busy.delete(user)}
})
onNet('nullwire:public',(text,replyId)=>{
 const id=global.source,me=profiles.get(id),now=Date.now()
 if(!sessions.has(id)||!me)return
 if(!names[me])return reply(id,'error','Choose a username first.')
 if(typeof text!=='string'||!text.trim()||text.length>300)return reply(id,'error','Enter 1-300 characters.')
 if(now<(cool.get(id)||0))return reply(id,'error','Wait a moment before sending again.')
 const original=replyId?publicChat.find(r=>r[3]===replyId):null
 if(replyId&&!original)return reply(id,'error','That message has expired. Cancel the reply and choose another message.')
 cool.set(id,now+2000)
 const line=[names[me],text.trim(),now,now+'-'+id,original?original.slice(0,4):null]
 publicChat.push(line)
 if(publicChat.length>100)publicChat.shift()
 SetResourceKvp('public_chat',JSON.stringify(publicChat))
 auditRecord(id,'Dark Chat',original?'Public reply':'Public message',(original?'Reply to @'+original[0]+': ':'')+text.trim())
 for(const p of sessions)reply(p,'public',JSON.stringify(line))
 if(original&&original[0]!==names[me]&&retired[original[0]]!==me){
   for(const p of getPlayers()){
     const license=GetPlayerIdentifierByType(String(p),'license')
     if(license&&(names[license]===original[0]||retired[original[0]]===license))emitNet('nullwire:ping',Number(p),names[me],line[3],sessions.has(Number(p)))
   }
 }
})


onNet('nullwire:deletePublic',messageId=>{
 const id=global.source
 if(!sessions.has(id)||!profiles.has(id))return
 if(!canDelete(id))return reply(id,'error','Administrator permission required.')
 if(typeof messageId!=='string'||messageId.length>80)return
 const index=publicChat.findIndex(line=>line[3]===messageId)
 if(index<0)return reply(id,'error','This message is no longer available.')
 const removedLine=publicChat[index]
 publicChat.splice(index,1)
 for(const row of publicChat)if(row[4]&&row[4][3]===messageId)row[4]=null
 SetResourceKvp('public_chat',JSON.stringify(publicChat))
 console.log('[NULLWIRE] Admin '+id+' removed public message '+messageId)
 auditRecord(id,'Moderation','Chat message deleted','@'+removedLine[0]+': '+removedLine[1])
 for(const p of sessions)reply(p,'removed',messageId)
})
onNet('nullwire:deleteListing',listing=>{
 const id=global.source,me=profiles.get(id)
 if(!sessions.has(id)||!me||typeof listing!=='string'||listing.length>96)return
 const index=posts.findIndex(v=>v[0]===1&&v[5]===listing)
 if(index<0||owners[listing]!==me)return reply(id,'error','Only the owner of an active listing can remove it.')
 const removedTitle=posts[index][1]
 posts.splice(index,1)
 delete owners[listing]
 SetResourceKvp('board_v1',JSON.stringify(posts))
 SetResourceKvp('market_owners',JSON.stringify(owners))
 auditRecord(id,'Market','Listing removed',removedTitle)
 for(const player of sessions)reply(player,'listingRemoved',listing)
})

// NULLWIRE heist bundle store. All prices, items and quantities are server-owned.
const canStore=id=>['admin','god','command.nullwirestore','nullwire.store'].some(ace=>IsPlayerAceAllowed(String(id),ace))
const storeKey='nullwire_store_v1',storeLimit=40,storeItemLimit=24
const bundleSeeds=[
 {id:'bundle-street',revision:1,title:'Street Crew',description:'Starter RP gear for a small crew.',price:3,active:true,items:[{item:'lockpick',quantity:2},{item:'radio',quantity:1}]},
 {id:'bundle-digital',revision:1,title:'Digital Access',description:'Electronic RP inventory pack.',price:6,active:true,items:[{item:'electronickit',quantity:2},{item:'trojan_usb',quantity:1},{item:'security_card_01',quantity:1}]},
 {id:'bundle-vault',revision:1,title:'Vault Crew',description:'Advanced heist RP equipment pack.',price:10,active:true,items:[{item:'drill',quantity:1},{item:'advancedlockpick',quantity:2},{item:'security_card_02',quantity:1}]}
]
function validateBundle(raw){
 if(!raw||typeof raw!=='object'||Array.isArray(raw)||typeof raw.title!=='string'||typeof raw.description!=='string'||raw.title.length>64||raw.description.length>500||!raw.title.trim()||/[\r\n]/.test(raw.title)||typeof raw.active!=='boolean'||!Number.isSafeInteger(raw.price)||raw.price<1||raw.price>100||!Array.isArray(raw.items)||!raw.items.length||raw.items.length>12)return null
 let total=0;const seen=new Set(),items=[]
 for(const entry of raw.items){
   if(!entry||typeof entry.item!=='string'||!catalog.has(entry.item)||entry.item==='markedbills'||seen.has(entry.item)||!Number.isSafeInteger(entry.quantity)||entry.quantity<1||entry.quantity>storeItemLimit)return null
   total+=entry.quantity;if(total>storeItemLimit)return null
   seen.add(entry.item);items.push({item:entry.item,quantity:entry.quantity})
 }
 return {title:raw.title.trim(),description:raw.description.trim(),price:raw.price,active:raw.active,items}
}
let bundles=bundleSeeds.map(b=>({...b,items:b.items.filter(i=>catalog.has(i.item))})).filter(b=>b.items.length),storeReady=true
try{
 const raw=GetResourceKvpString(storeKey)
 if(raw){
   const data=JSON.parse(raw)
   if(!Array.isArray(data)||data.length>storeLimit||new Set(data.map(b=>b.id)).size!==data.length||data.some(b=>!b||typeof b.id!=='string'||!Number.isSafeInteger(b.revision)||b.revision<1||!validateBundle(b)))throw Error('Invalid bundle data')
   bundles=data
 }
}catch(e){storeReady=false;bundles=[];console.error('[NULLWIRE] Store data unreadable; store disabled to protect saved bundles.',e)}
const storeRequests=new Map(),storePurchases=new Map()
function storeFeed(id){
 const admin=canStore(id)
 return {admin,ready:storeReady,bundles:bundles.filter(b=>admin||b.active).map(b=>({...b,items:b.items.map(i=>({...i,label:catalog.get(i.item)||i.item}))}))}
}
function sendStore(id,ack='',operation=''){reply(id,'storeData',JSON.stringify({...storeFeed(id),ack,operation}))}
function syncStore(actor,id,operation){for(const p of sessions)sendStore(p,p===actor?id:'',p===actor?operation:'')}
function storeAccess(id,admin=false){
 if(!sessions.has(id)||!profiles.has(id))return false
 if(admin&&!canStore(id)){reply(id,'error','Administrator permission required.');return false}
 if(!storeReady){reply(id,'error','Heist store storage is unavailable. Contact the city admin.');return false}
 return true
}
function saveStore(next){SetResourceKvp(storeKey,JSON.stringify(next));bundles=next}
onNet('nullwire:storeRequest',()=>{
 const id=global.source;if(!sessions.has(id)||!profiles.has(id))return
 const now=Date.now();if((storeRequests.get(id)||0)>now)return;storeRequests.set(id,now+1000);sendStore(id)
})
onNet('nullwire:bundleSave',payload=>{
 const id=global.source;if(!storeAccess(id,true))return
 if(typeof payload!=='string'||payload.length>15000)return reply(id,'error','Invalid bundle.')
 let raw;try{raw=JSON.parse(payload)}catch{return reply(id,'error','Invalid bundle.')}
 const data=validateBundle(raw)
 if(!data||typeof raw.id!=='string'||raw.id.length>96)return reply(id,'error','Enter a name, 1–100 Marked Money price, and up to 24 total items (12 different items).')
 let next=bundles.slice(),saved
 if(raw.id){
   const index=next.findIndex(b=>b.id===raw.id)
   if(index<0||next[index].revision!==raw.revision)return reply(id,'error','Bundle changed. Reopen it and try again.')
   saved={...data,id:raw.id,revision:next[index].revision+1};next[index]=saved
 }else{
   if(next.length>=storeLimit)return reply(id,'error','Maximum 40 bundles. Delete an old one first.')
   saved={...data,id:'bundle-'+Date.now()+'-'+Math.random().toString(36).slice(2),revision:1};next.unshift(saved)
 }
 try{saveStore(next)}catch(e){console.error('[NULLWIRE] Store save failed',e);return reply(id,'error','Could not save bundle.')}
 auditRecord(id,'Store',raw.id?'Bundle edited':'Bundle created',saved.title+' / '+saved.price+' markedbills / '+(saved.active?'available':'hidden'))
 syncStore(id,saved.id,'saved')
})
onNet('nullwire:bundleRemove',(bundleId,revision)=>{
 const id=global.source;if(!storeAccess(id,true))return
 if(typeof bundleId!=='string'||bundleId.length>96)return
 const found=bundles.find(b=>b.id===bundleId)
 if(!found||found.revision!==revision)return reply(id,'error','Bundle changed. Reopen it and try again.')
 try{saveStore(bundles.filter(b=>b.id!==bundleId))}catch(e){console.error('[NULLWIRE] Store delete failed',e);return reply(id,'error','Could not delete bundle.')}
 auditRecord(id,'Store','Bundle deleted',found.title);syncStore(id,bundleId,'removed')
})
function storeInventoryRows(inventory,id,item){
 const result=inventory.GetItemsByName(Number(id),item)
 if(result==null)throw Error('Inventory unavailable')
 return Object.values(result).filter(r=>r&&r.name===item&&Number.isInteger(r.slot)&&r.slot>0&&Number.isSafeInteger(r.amount)&&r.amount>0).map(r=>({slot:r.slot,amount:r.amount,info:r.info||{}})).sort((a,b)=>a.slot-b.slot)
}
const storeCount=rows=>rows.reduce((n,r)=>n+r.amount,0)
function deliverBundle(id,bundle){
 const inventory=global.exports['qb-inventory'],player=Number(id),read=item=>storeInventoryRows(inventory,id,item)
 const removed=[],added=[];let failure='',manual=false
 try{
   let funds=read('markedbills');const before=storeCount(funds)
   if(before<bundle.price)return {ok:false,message:'Not enough Marked Money. You need '+bundle.price+' markedbills items.'}
   let remaining=bundle.price
   for(const row of funds){
     const n=Math.min(remaining,row.amount)
     manual=true
     const accepted=inventory.RemoveItem(player,'markedbills',n,row.slot,'nullwire-store-payment')
     manual=false
     if(!accepted)throw Error('Payment declined')
     removed.push({quantity:n,info:row.info});remaining-=n;if(!remaining)break
   }
   manual=true
   if(remaining||storeCount(read('markedbills'))!==before-bundle.price)throw Error('Payment balance mismatch')
   manual=false
   // One unit per insertion handles unique and stackable inventory items correctly.
   for(const entry of bundle.items)for(let n=0;n<entry.quantity;n++){
     const beforeRows=read(entry.item),bySlot=new Map(beforeRows.map(r=>[r.slot,r.amount]))
     if(typeof inventory.CanAddItem==='function'&&!inventory.CanAddItem(player,entry.item,1))throw Error('Not enough inventory space')
     manual=true
     const accepted=inventory.AddItem(player,entry.item,1,false,{},'nullwire-store-delivery')
     if(!accepted){manual=false;throw Error('Inventory refused bundle item')}
     const after=read(entry.item),deltas=after.map(r=>({item:entry.item,slot:r.slot,quantity:r.amount-(bySlot.get(r.slot)||0)})).filter(r=>r.quantity>0)
     added.push(...deltas)
     if(storeCount(after)!==storeCount(beforeRows)+1||deltas.reduce((n,r)=>n+r.quantity,0)!==1)throw Error('Inventory delivery balance mismatch')
     manual=false
   }
   return {ok:true}
 }catch(e){
   failure=String(e.message||e);console.warn('[NULLWIRE] Bundle purchase failed for '+id+' ('+bundle.id+'): '+failure)
   // Roll back precisely the delivered quantities from their actual slots before refunding payment.
   for(const row of added.reverse())try{if(!inventory.RemoveItem(player,row.item,row.quantity,row.slot,'nullwire-store-rollback',true))throw Error('Rollback declined')}catch(err){manual=true;console.error('[NULLWIRE] Bundle rollback requires administrator review',id,bundle.id,row.item,row.quantity,err)}
   if(!manual)for(const row of removed)try{if(!inventory.AddItem(player,'markedbills',row.quantity,false,row.info,'nullwire-store-refund',true))throw Error('Refund declined')}catch(err){manual=true;console.error('[NULLWIRE] Bundle refund requires administrator review',id,bundle.id,row.quantity,err)}
   if(manual){auditRecord(id,'Store','Purchase needs review',bundle.title+' / '+bundle.price+' markedbills / '+failure);return {ok:false,message:'Purchase needs admin review. Contact staff before retrying.'}}
   return {ok:false,message:removed.length?'Purchase failed. Marked Money refunded. Check your inventory space.':'Purchase failed. Payment was not completed.'}
 }
}
onNet('nullwire:bundleBuy',(bundleId,revision)=>{
 const id=global.source,user=profiles.get(id)
 if(!storeAccess(id)||!user||busy.has(user))return
 const bundle=bundles.find(b=>b.id===bundleId&&b.active)
 if(!bundle||bundle.revision!==revision)return reply(id,'error','Bundle is unavailable or has changed. Refresh the store.')
 const now=Date.now();if((storePurchases.get(id)||0)>now)return reply(id,'error','Wait three seconds between purchases.')
 storePurchases.set(id,now+3000);busy.add(user)
 try{
   const result=deliverBundle(id,bundle)
   if(!result.ok)return reply(id,'error',result.message)
   auditRecord(id,'Store','Bundle purchased',bundle.title+' / paid '+bundle.price+' markedbills')
   emitNet('qb-inventory:client:updateInventory',id)
   reply(id,'bundlePurchased',JSON.stringify({id:bundle.id,title:bundle.title,price:bundle.price}))
 }finally{busy.delete(user)}
})
on('playerDropped',()=>{storeRequests.delete(global.source);storePurchases.delete(global.source)})


// Astro reader is bundled into the original server entrypoint for reliable resource restarts.
try{(()=>{
// Read-only public Astro documentation reader. Separate from gameplay server code.
const https=require('https')
const website='https://www.astroroleplay.net'
const pageCache=new Map(),lastRequest=new Map(),clientRequest=new Map()
let active=0,windowStart=0,windowCount=0
const maxResponse=180000,maxText=50000,cacheTTL=300000
function safePath(path){
 if(typeof path!=='string'||path.length>220||!path.startsWith('/')||path.includes('//')||path.includes('..')||!/^\/[A-Za-z0-9_\/-]*(?:\.md|\.txt)?$/.test(path))return null
 path=path.replace(/\/+$/,'')||'/'
 if(path==='/llms.txt')return path
 if(path.endsWith('.txt'))return null
 if(path==='/')return '/welcome-to-astro-roleplay.md'
 return path.endsWith('.md')?path:path+'.md'
}
function allowedUrl(url){
 return url.protocol==='https:'&&['www.astroroleplay.net','astroroleplay.net'].includes(url.hostname)&&!url.port&&!url.username&&!url.password&&!url.search&&!!safePath(url.pathname)
}
function download(url,redirects=0){
 return new Promise((resolve,reject)=>{
   if(!allowedUrl(url)||redirects>2)return reject(Error('Invalid site redirect'))
   let settled=false,request,timer
   const finish=(err,value)=>{if(settled)return;settled=true;clearTimeout(timer);if(err)reject(err);else resolve(value)}
   timer=setTimeout(()=>{request?.destroy();finish(Error('Request timed out'))},4500)
   try{
     request=https.get(url,{headers:{Accept:'text/markdown, text/plain;q=0.9','User-Agent':'AstroRP-Workstation/1.0','Accept-Encoding':'identity'}},res=>{
       const status=res.statusCode||0
       if([301,302,303,307,308].includes(status)){
         res.resume();let next;try{next=new URL(res.headers.location||'',url)}catch{return finish(Error('Invalid redirect'))}
         if(!allowedUrl(next)||redirects>=2)return finish(Error('Site redirected outside the allowed network'))
         clearTimeout(timer);settled=true;download(next,redirects+1).then(resolve,reject);return
       }
       if(status!==200){res.resume();return finish(Error('Website returned '+status))}
       const encoding=String(res.headers['content-encoding']||'identity').toLowerCase();if(encoding!=='identity'){res.resume();return finish(Error('Unsupported page encoding'))}
       const chunks=[];let length=0
       res.on('data',chunk=>{length+=chunk.length;if(length>maxResponse){res.destroy();finish(Error('Page exceeds reader size limit'))}else chunks.push(chunk)})
       res.on('error',e=>finish(e));res.on('end',()=>{
         let body=Buffer.concat(chunks).toString('utf8').replace(/^\uFEFF/,'').trim()
         if(!body||/^\s*(?:<!doctype\s+html|<html\b|<head\b|<body\b)/i.test(body)||String(res.headers['content-type']||'').toLowerCase().includes('text/html')&&!/^\s*(?:#|>|---|\[)/.test(body))return finish(Error('Website did not return a readable public document'))
         const truncated=Buffer.byteLength(body,'utf8')>maxText
         if(truncated)body=Buffer.from(body,'utf8').subarray(0,maxText).toString('utf8')
         finish(null,{body,truncated})
       })
     });request.on('error',e=>finish(e))
   }catch(e){finish(e)}
 })
}
function sendPage(id,token,path,value){
 // Node callbacks return via the game thread before invoking a FiveM native.
 setImmediate(()=>{if(clientRequest.get(id)!==token)return;emitNet('nullwire:siteResult',id,JSON.stringify({token,path,...value}))})
}
onNet('nullwire:siteRead',(token,rawPath)=>{
 const id=Number(global.source),path=safePath(rawPath)
 if(!Number.isInteger(id)||id<=0||typeof token!=='string'||!/^[A-Za-z0-9-]{1,70}$/.test(token)||!path)return
 const now=Date.now();clientRequest.set(id,token)
 if((lastRequest.get(id)||0)>now)return sendPage(id,token,path,{ok:false,error:'Please wait a second and press Refresh.'})
 lastRequest.set(id,now+750)
 const old=pageCache.get(path);if(old&&old.until>now)return sendPage(id,token,path,{ok:true,...old.page,cached:true})
 if(now-windowStart>60000){windowStart=now;windowCount=0}
 if(active>=4||windowCount>=40)return sendPage(id,token,path,{ok:false,error:'The city website reader is busy. Press Refresh in a moment.'})
 active++;windowCount++
 ;(async()=>{
   try{
     let result
     try{result=await download(new URL(website+path))}
     catch(first){
       if(path.endsWith('.md')){const plain=path==='/welcome-to-astro-roleplay.md'?'/':path.slice(0,-3);result=await download(new URL(website+plain))}else throw first
     }
     pageCache.set(path,{until:Date.now()+cacheTTL,page:result});if(pageCache.size>36)pageCache.delete(pageCache.keys().next().value)
     sendPage(id,token,path,{ok:true,...result,cached:false})
   }catch(e){
     console.warn('[NULLWIRE] Astro website reader: '+String(e.message||e).slice(0,180))
     sendPage(id,token,path,{ok:false,error:'The public page could not be retrieved. Try Refresh or open the official website externally.'})
   }finally{active--}
 })()
})
on('playerDropped',()=>{const id=Number(global.source);lastRequest.delete(id);clientRequest.delete(id)})

 console.log("[NULLWIRE] Official site reader initialized")
})()}catch(e){console.warn("[NULLWIRE] Live site reader unavailable; offline pages still work.",e);onNet("nullwire:siteRead",(token,path)=>{if(typeof token==="string"&&token.length<=70)reply(global.source,"siteResult",JSON.stringify({token,path,ok:false,error:"Live reader unavailable. Use cached pages or open the official website."}))})}
