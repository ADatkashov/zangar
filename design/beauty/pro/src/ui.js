/* Components and icons shared by the Beauty references of this app. */
const P={home:'M3 11l9-8 9 8v9a1 1 0 01-1 1h-5v-6H9v6H4a1 1 0 01-1-1z',cal:'M4 6h16v15H4zM4 10h16M8 3v5M16 3v5',calok:'M4 6h16v15H4zM4 10h16M8 3v5M16 3v5M9 15l2 2 4-4',
team:'M9 11a4 4 0 100-8 4 4 0 000 8zM2 21c0-4 3-6 7-6s7 2 7 6M16 3.5a4 4 0 010 7.5M18 15c2.5.6 4 2.6 4 6',user:'M12 12a4.5 4.5 0 100-9 4.5 4.5 0 000 9zM4 21c0-4.5 3.5-6.5 8-6.5s8 2 8 6.5',
wallet:'M3 7a2 2 0 012-2h13v4M3 7v11a2 2 0 002 2h16V9H5a2 2 0 01-2-2zM16 14.5h2',more:'M5 12h.01M12 12h.01M19 12h.01',bell:'M6 9a6 6 0 0112 0c0 7 2 8 2 8H4s2-1 2-8M10 21h4',
back:'M20 12H4M10 6l-6 6 6 6',chev:'M9 6l6 6-6 6',down:'M6 9l6 6 6-6',plus:'M12 5v14M5 12h14',x:'M6 6l12 12M18 6L6 18',check:'M4 12l5 5L20 6',clock:'M12 21a9 9 0 100-18 9 9 0 000 18zM12 7v5l3 2',
filter:'M4 7h10M18 7h2M4 17h4M12 17h8M16 4v6M10 14v6',search:'M11 18a7 7 0 100-14 7 7 0 000 14zM16 16l5 5',chat:'M4 5h16v12H9l-5 4z',send:'M4 4l17 8-17 8 3-8zM7 12h8',phone:'M5 3h4l2 5-3 2c1 3 3 5 6 6l2-3 5 2v4c0 1-1 2-2 2C10 21 3 14 3 5c0-1 1-2 2-2z',
scissors:'M6 9a3 3 0 100-6 3 3 0 000 6zM6 21a3 3 0 100-6 3 3 0 000 6zM8 8l12 10M8 16L20 6',star:'M12 3l2.7 5.6 6.1.8-4.5 4.3 1.1 6.1L12 16.9l-5.4 2.9 1.1-6.1-4.5-4.3 6.1-.8z',pin:'M12 21s7-6 7-11.5a7 7 0 10-14 0C5 15 12 21 12 21zM12 12a2.5 2.5 0 100-5 2.5 2.5 0 000 5z',
store:'M4 9l1-5h14l1 5a3 3 0 01-5.3 1.5 3.3 3.3 0 01-5.4 0A3 3 0 014 9zM5 12v9h14v-9M10 21v-5h4v5',image:'M4 5h16v14H4zM4 16l5-5 4 4 2-2 5 5M15.5 9.5h.01',camera:'M4 8h4l2-3h4l2 3h4v11H4zM12 17a3.5 3.5 0 100-7 3.5 3.5 0 000 7z',
chart:'M4 20V4M4 20h16M8 16v-4M12 16V8M16 16v-6',gear:'M12 15a3 3 0 100-6 3 3 0 000 6zM12 2v3M12 19v3M2 12h3M19 12h3M5 5l2 2M17 17l2 2M19 5l-2 2M7 17l-2 2',door:'M6 21V3h12v18M4 21h16M14 12h.01',
shield:'M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6zM9 12l2 2 4-4',wifi:'M2 9a15 15 0 0120 0M5 13a10 10 0 0114 0M9 17a4 4 0 016 0M3 3l18 18',alert:'M12 4l10 17H2zM12 10v5M12 18h.01',info:'M12 21a9 9 0 100-18 9 9 0 000 18zM12 11v6M12 7.5h.01',
swap:'M4 8h15l-4-4M20 16H5l4 4',edit:'M4 20h4L20 8l-4-4L4 16zM13 7l4 4',pause:'M9 5v14M15 5v14',block:'M12 21a9 9 0 100-18 9 9 0 000 18zM6 6l12 12',sun:'M12 16a4 4 0 100-8 4 4 0 000 8zM12 2v2M12 20v2M2 12h2M20 12h2M5 5l1.5 1.5M17.5 17.5L19 19M19 5l-1.5 1.5M6.5 17.5L5 19',
doc:'M6 3h9l4 4v14H6zM9 12h7M9 16h7',play:'M7 4l13 8-13 8z',wrench:'M14 7a4 4 0 015-4l-3 3 2 2 3-3a4 4 0 01-5 5L8 18a2 2 0 01-3-3z',money:'M3 6h18v12H3zM12 15a3 3 0 100-6 3 3 0 000 6z',mail:'M3 5h18v14H3zM3 7l9 6 9-6',lock:'M6 11h12v10H6zM8 11V7a4 4 0 018 0v4'};
const i=(n,s)=>`<svg class="i" viewBox="0 0 24 24"${s?` style="width:${s}px;height:${s}px"`:''}><path d="${P[n]}"/></svg>`;
const statusBar=()=>`<div class="status"><span>9:41</span><svg viewBox="0 0 58 13"><path d="M0 9h3v4H0zM5 6h3v7H5zM10 3h3v10h-3zM15 0h3v13h-3zM25 4q7-6 14 0l-2 2q-5-4-10 0zM29 8q3-3 6 0l-3 4zM43 2h12v9H43zM56 5h2v3h-2z"/></svg></div>`;
const row=(a,cls='')=>`<div class="row ${cls}">${a}</div>`;
const card=(a,style='')=>`<div class="card" style="${style}">${a}</div>`;
const col=(a,b,c='')=>`<div class="col"><span class="t">${a}</span>${b?`<span class="m">${b}</span>`:''}${c?`<span class="m">${c}</span>`:''}</div>`;
const chip=(t,k='pri')=>`<span class="chip ${k}">${t}</span>`;
const ico=(n,cls='')=>`<span class="ico ${cls}">${i(n)}</span>`;
const ava=t=>`<span class="ico round">${t}</span>`;
const li=(lead,title,sub,trail=i('chev'))=>`<div class="li">${lead||''}${col(title,sub)}${trail.startsWith('<svg')?trail.replace('class="i"','class="i chev"'):trail}</div>`;
const list=a=>`<div class="list">${a.join('')}</div>`;
const pills=(a,on=0)=>`<div class="chips">${a.map((t,k)=>`<span class="pill ${k===on?'on':''}">${t}</span>`).join('')}</div>`;
const seg=(a,on=0)=>`<div class="seg">${a.map((t,k)=>`<span class="${k===on?'on':''}">${t}</span>`).join('')}</div>`;
const field=(label,value,icon,cls='')=>`<div class="field ${cls}"><div class="col"><small>${label}</small><span class="one">${value}</span></div>${icon?i(icon):''}</div>`;
const tog=on=>`<span class="tog ${on?'on':''}"></span>`;
const chk=on=>`<span class="chk ${on?'on':''}">${on?i('check'):''}</span>`;
const radio=on=>`<span class="radio ${on?'on':''}"></span>`;
const btn=(t,cls='',ic='')=>`<div class="btn ${cls}">${ic?i(ic):''}${t}</div>`;
const note=(t,ic='info',cls='')=>`<div class="note ${cls}">${i(ic,20)}<span>${t}</span></div>`;
const lbl=t=>`<div class="lbl">${t}</div>`;
const kpi=(v,t,extra='')=>`<div class="kpi"><b>${v}</b><span class="m">${t}</span>${extra}</div>`;
const sheet=(title,body,center)=>`<div class="scrim ${center?'center':''}"><div class="sheet">${center?'':'<div class="grab"></div>'}<h2 style="font-size:18px">${title}</h2>${body}</div></div>`;
const msg=(t,time,me)=>`<div class="msg ${me?'me':''}">${t}<time>${time}</time></div>`;
/* day grid: cols = header labels, ev = [col, startHour, hours, kind, title, sub] */
const dayCal=(cols,ev,from=10,to=19,now=11.6)=>{const n=to-from,w=(k)=>`calc(38px + (100% - 38px) * ${k/cols.length})`;
return `<div class="cal grow"><div class="calhead" style="grid-template-columns:38px repeat(${cols.length},1fr)"><span></span>${cols.map(c=>`<span>${c}</span>`).join('')}</div><div class="calgrid">
${Array.from({length:n},(_,k)=>`<div class="hl" style="top:${k/n*100}%">${from+k}:00</div>`).join('')}${cols.map((c,k)=>`<div class="vl" style="left:${w(k)}"></div>`).join('')}
${ev.map(([c,s,h,k,t,sub])=>`<div class="ev ${k}" style="left:calc(${w(c)} + 2px);width:calc((100% - 38px)/${cols.length} - 4px);top:calc(${(s-from)/n*100}% + 1px);height:calc(${h/n*100}% - 2px)"><b>${t}</b>${sub||''}</div>`).join('')}
${now?`<div class="now" style="top:${(now-from)/n*100}%"></div>`:''}</div></div>`;};
const weekStrip=(on=0,counts=[6,4,7,5,9,8,0])=>`<div class="week">${['Пн','Вт','Ср','Чт','Пт','Сб','Вс'].map((d,k)=>`<div class="${k===on?'on':''}">${d}<b>${[28,29,30,31,1,2,3][k]}</b>${counts[k]||'—'}</div>`).join('')}</div>`;
const monthGrid=(counts)=>`<div class="card" style="padding:10px 6px"><div class="month">${['Пн','Вт','Ср','Чт','Пт','Сб','Вс'].map(d=>`<div class="m" style="height:22px">${d}</div>`).join('')}${[30,...Array.from({length:31},(_,k)=>k+1),1,2,3].map((d,k)=>{const off=k<1||k>31,c=off?'':counts[(d*3)%counts.length];return `<div class="${off?'off':''} ${d===28&&!off?'on':''}">${d}<small>${c||'&nbsp;'}</small></div>`;}).join('')}</div></div>`;
const skel=kind=>{const l=(w,h=12,r=8)=>`<div class="sk" style="width:${w};height:${h}px;border-radius:${r}px"></div>`;
const item=()=>card(row(l('40px',40,14)+`<div class="col" style="flex:1;gap:8px">${l('70%')}${l('45%',10)}</div>`+l('48px',20,99)));
if(kind==='calendar')return l('100%',38,14)+`<div class="card grow" style="display:grid;grid-template-columns:repeat(3,1fr);gap:8px;align-content:start">${[70,110,50,90,60,120,100,60,80,70,110,50].map(h=>l('100%',h)).join('')}</div>`;
if(kind==='dashboard')return `<div class="kpis">${[1,2,3,4].map(()=>card(l('50%',24)+'<br>'+l('80%',10))).join('')}</div>`+l('40%',16)+item()+item()+item();
if(kind==='detail')return card(l('60%',18)+'<br>'+l('40%')+'<br>'+l('90%'))+item()+item()+card(l('80%')+'<br>'+l('65%')+'<br>'+l('75%'));
if(kind==='form')return [1,2,3,4,5].map(()=>l('35%',10)+l('100%',52,12)).join('');
if(kind==='chat')return ['60%','45%','70%','40%','65%'].map((w,k)=>`<div class="sk" style="width:${w};height:54px;border-radius:16px;align-self:${k%2?'flex-end':'flex-start'}"></div>`).join('');
return l('100%',38,14)+item()+item()+item()+item()+item();};
const stateView=(ic,title,text,action)=>`<div class="state grow"><div class="c">${i(ic)}</div><h3>${title}</h3><p class="m">${text}</p>${action?btn(action):''}</div>`;
