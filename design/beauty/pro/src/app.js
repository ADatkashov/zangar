/* Renders one screen: ?s=<id>&t=light|dark&st=default|loading|empty|error|offline. Without ?s it lists all screens. */
const q=new URLSearchParams(location.search),theme=q.get('t')||'light',state=q.get('st')||'default';
document.documentElement.dataset.theme=theme;document.documentElement.dataset.app=APP;
const root=document.getElementById('root'),sc=SCREENS.find(x=>x.id===q.get('s'));
if(!sc){root.innerHTML='<div class="gallery"><h1>'+APP+' / Beauty</h1>'+SCREENS.map(s=>`<p><b>${s.id}</b> ${s.title}: ${['default',...s.states].map(st=>['light','dark'].map(t=>`<a href="?s=${s.id}&t=${t}&st=${st}">${st}/${t}</a>`).join('')).join('')}</p>`).join('')+'</div>';}
else{
 let body=sc.body(),actions=sc.actions?sc.actions():'',overlay=sc.overlay?sc.overlay():'',compose=sc.compose||'',head=sc.head;
 if(state!=='default'){overlay='';compose='';actions='';
  head={...head,bottom:'',sub:state==='empty'?head.sub:''};
  if(state==='loading')body=skel(sc.skeleton);
  if(state==='empty')body=stateView(...sc.empty);
  if(state==='error')body=stateView('alert',sc.errorTitle||'Не удалось загрузить','Сервер не ответил. Данные не изменены — попробуйте ещё раз.','Повторить');
  if(state==='offline')body=stateView('wifi','Нет соединения','Проверьте интернет. Изменения без связи не сохраняются.','Повторить');}
 root.innerHTML=`<div class="phone">${chrome(head,sc)}<div class="body">${body}</div>${actions?`<div class="actions">${actions}</div>`:''}${compose}${sc.nav!=null?nav(sc.nav):''}${overlay}</div>`;
}
