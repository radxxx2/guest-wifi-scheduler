cat << 'EOF1' > /jffs/addons/guest-wifi-scheduler/guest-wifi-scheduler.asp
<!DOCTYPE html>
<html><head><meta charset="utf-8"><title>Guest Wifi Scheduler</title>
<link rel="stylesheet" href="index_style.css">
<link rel="stylesheet" href="form_style.css">
<script src="/js/jquery.js"></script>
<script src="/state.js"></script>
<script src="/general.js"></script>
<script src="/popup.js"></script>
<style>
.gws-wrap{background:#2B373B;padding:16px;border-radius:4px;color:#FFF;font-family:Verdana,Arial,sans-serif;}
.gws-sub{color:#CBD5D9;font-size:12px;margin:8px 0 12px 0;}
.gws-top{display:flex;justify-content:space-between;align-items:center;margin:12px 0;flex-wrap:wrap;gap:10px;}
.gws-select{background:#39464B;color:#FFF;border:1px solid #65777E;padding:6px 10px;font-size:12px;}
.gws-icons button{width:32px;height:32px;border-radius:50%;border:1px solid #8A9BA2;background:#3A474C;color:#FFF;cursor:pointer;font-size:15px;margin-left:6px;}
.gws-grid{width:100%;border-collapse:collapse;margin-top:8px;}
.gws-grid th{font-size:11px;color:#CBD5D9;font-weight:normal;text-align:left;padding:4px 0;}
.gws-day{width:48px;font-size:12px;color:#FFF;padding:8px 4px;}
.gws-day.today span{border-bottom:2px solid #2CE5E5;padding-bottom:2px;}
.gws-track{position:relative;height:22px;background:#5A666A;border-bottom:4px solid #2B373B;}
.gws-bar{position:absolute;top:0;height:22px;background:#F39C12;}
.gws-bar.on{background:#2E86DE;}
.gws-legend{display:flex;align-items:center;gap:16px;margin-top:12px;font-size:12px;color:#E0E6E8;}
.gws-swatch{width:14px;height:14px;background:#F39C12;display:inline-block;margin-right:6px;vertical-align:middle;}
.gws-swatch.on{background:#2E86DE;}
.gws-modal-bg{display:none;position:fixed;inset:0;background:rgba(0,0,0,0.65);z-index:9999;align-items:center;justify-content:center;}
.gws-modal{background:#273236;border:1px solid #4F6066;width:380px;padding:20px;color:#FFF;border-radius:4px;}
.gws-mhead{display:flex;justify-content:space-between;align-items:center;margin-bottom:14px;font-size:14px;font-weight:bold;}
.gws-row{display:flex;align-items:center;justify-content:space-between;margin:12px 0;font-size:12px;}
.gws-row select{background:#39464B;color:#FFF;border:1px solid #65777E;padding:6px 12px;font-size:13px;}
.gws-days{display:flex;justify-content:space-between;margin:14px 0;}
.gws-pill{width:40px;height:40px;border-radius:50%;border:1px solid #7E8E94;background:transparent;color:#FFF;font-size:11px;cursor:pointer;}
.gws-pill.active{background:#F39C12;border-color:#F39C12;color:#FFF;font-weight:bold;}
.gws-pill.active.on{background:#2E86DE;border-color:#2E86DE;}
.gws-actions{display:flex;justify-content:space-between;margin-top:18px;gap:10px;}
.gws-btn{background:#39464B;border:1px solid #63757B;color:#FFF;padding:8px 26px;border-radius:16px;cursor:pointer;font-weight:bold;}
</style>
<script>
var custom_settings = <% get_custom_settings(); %>;
var DAYS = ["SUN","MON","TUE","WED","THU","FRI","SAT"];
var SLOTS = [
  {id:"wl0.1",label:"2.4 GHz Guest 1 - <% nvram_get("wl0.1_ssid"); %>"},
  {id:"wl0.2",label:"2.4 GHz Guest 2 - <% nvram_get("wl0.2_ssid"); %>"},
  {id:"wl0.3",label:"2.4 GHz Guest 3 - <% nvram_get("wl0.3_ssid"); %>"},
  {id:"wl1.1",label:"5 GHz Guest 1 - <% nvram_get("wl1.1_ssid"); %>"},
  {id:"wl1.2",label:"5 GHz Guest 2 - <% nvram_get("wl1.2_ssid"); %>"},
  {id:"wl1.3",label:"5 GHz Guest 3 - <% nvram_get("wl1.3_ssid"); %>"}
];
var rules = [], listView = false, modalDays = [false,false,false,false,true,false,false];
function toMins(hm){var p=hm.split(":");return (+p[0])*60+(+p[1]);}
function parseRules(s){
  if(!s) return [];
  return s.split(";").filter(Boolean).map(function(x){
    var p=x.split(","), ds=[];
    p[1].split(",").forEach(function(t){
      if(t.indexOf("-")>-1){var r=t.split("-");for(var d=+r[0];d<=+r[1];d++) ds.push(d);} else ds.push(+t);
    });
    return {iface:p[0],days:ds,start:p[2],end:p[3],mode:(p[4]==="on"?"on":"off")};
  });
}
function serializeRules(){
  var out=[];
  rules.forEach(function(r){
    var s=r.days.slice().sort(function(a,b){return a-b;}); if(!s.length) return;
    var a=s[0], b=s[0], m=(r.mode==="on"?"on":"off");
    for(var i=1;i<=s.length;i++){
      if(s[i]===b+1){b=s[i];} else {out.push(r.iface+","+(a===b?""+a:a+"-"+b)+","+r.start+","+r.end+","+m);a=b=s[i];}
    }
  });
  return out.join(";");
}
cat << 'EOF2' >> /jffs/addons/guest-wifi-scheduler/guest-wifi-scheduler.asp
function fillTimes(){
  var sh=document.getElementById("m_sh"),eh=document.getElementById("m_eh");
  var sm=document.getElementById("m_sm"),em=document.getElementById("m_em");
  for(var h=0;h<=24;h++){var hv=(h<10?"0":"")+h;if(h<24)sh.add(new Option(hv,hv));eh.add(new Option(hv,hv));}
  for(var m=0;m<60;m+=5){var mv=(m<10?"0":"")+m;sm.add(new Option(mv,mv));em.add(new Option(mv,mv));}
  sh.value="21";sm.value="00";eh.value="24";em.value="00";
}
function render(){
  var iface=document.getElementById("gws_slot").value;
  var act=rules.filter(function(r){return r.iface===iface;});
  var gb=document.getElementById("gws_grid_box"),lb=document.getElementById("gws_list_box");
  gb.style.display=listView?"none":"block"; lb.style.display=listView?"block":"none";
  var td=(new Date()).getDay();
  var h='<table class="gws-grid"><tr><th></th><th>00:00</th><th>04:00</th><th>08:00</th><th>12:00</th><th>16:00</th><th>20:00</th><th style="text-align:right;">24:00</th></tr>';
  for(var d=0;d<7;d++){
    h+='<tr><td class="gws-day '+(d===td?'today':'')+'"><span>'+DAYS[d]+'</span></td><td colspan="7"><div class="gws-track">';
    act.forEach(function(r){
      if(r.days.indexOf(d)===-1) return;
      var l=(toMins(r.start)/1440)*100, wd=((toMins(r.end)-toMins(r.start))/1440)*100;
      var cls="gws-bar"+(r.mode==="on"?" on":"");
      var tag=(r.mode==="on"?"On: ":"Off: ");
      if(wd>0) h+='<div class="'+cls+'" style="left:'+l+'%;width:'+wd+'%;" title="'+tag+r.start+' - '+r.end+'"></div>';
    });
    h+='</div></td></tr>';
  }
  gb.innerHTML=h+'</table>';
  if(!act.length){lb.innerHTML='<div style="text-align:center;padding:42px;color:#B0BEC5;">No data in table.</div>';return;}
  var lh='<table width="100%" border="1" cellpadding="6" cellspacing="0" class="FormTable"><tr><th>Type</th><th>Days</th><th>Window</th><th>Action</th></tr>';
  rules.forEach(function(r,i){
    if(r.iface!==iface) return;
    var lbl=r.mode==="on"?'<span style="color:#5DADE2;">Ontime</span>':'<span style="color:#F39C12;">Offtime</span>';
    lh+='<tr><td>'+lbl+'</td><td>'+r.days.map(function(x){return DAYS[x];}).join(", ")+'</td><td>'+r.start+' - '+r.end+'</td><td><a href="#" style="color:#F39C12;" onclick="rules.splice('+i+',1);render();return false;">Delete</a></td></tr>';
  });
  lb.innerHTML=lh+'</table>';
}
function syncPills(){
  var isOn=document.getElementById("m_mode").value==="on";
  document.getElementById("m_title").innerText=isOn?"Ontime Schedule":"Offtime Schedule";
  for(var i=0;i<7;i++) document.getElementById("pill_"+i).className="gws-pill"+(modalDays[i]?" active"+(isOn?" on":""):"");
}
function toggleDay(i){modalDays[i]=!modalDays[i];syncPills();}
function openModal(){var t=(new Date()).getDay();modalDays=[0,1,2,3,4,5,6].map(function(i){return i===t;});document.getElementById("m_mode").value="off";syncPills();document.getElementById("m_allday").checked=false;document.getElementById("gws_modal_bg").style.display="flex";}
function closeModal(){document.getElementById("gws_modal_bg").style.display="none";}
function saveRule(){
  var p=[];for(var i=0;i<7;i++) if(modalDays[i]) p.push(i); if(!p.length) return;
  var ad=document.getElementById("m_allday").checked;
  var st=ad?"00:00":document.getElementById("m_sh").value+":"+document.getElementById("m_sm").value;
  var en=ad?"24:00":document.getElementById("m_eh").value+":"+document.getElementById("m_em").value;
  if(toMins(en)<=toMins(st)){alert("End Time must be later than Start Time.");return;}
  rules.push({iface:document.getElementById("gws_slot").value,days:p,start:st,end:en,mode:document.getElementById("m_mode").value});
  closeModal();render();
}
function clearSlot(){var f=document.getElementById("gws_slot").value;rules=rules.filter(function(r){return r.iface!==f;});render();}
function applySettings(){custom_settings.gws_rules=serializeRules();document.getElementById("amng_custom").value=JSON.stringify(custom_settings);showLoading();document.form.submit();}
function initial(){
  show_menu();
  var sel=document.getElementById("gws_slot");
  SLOTS.forEach(function(s){sel.add(new Option(s.label,s.id));});
  sel.value="wl1.1";fillTimes();rules=parseRules(custom_settings.gws_rules);
  document.getElementById("gws_clock").innerText=(new Date()).toString().slice(0,24);
  var pb=document.getElementById("gws_pills");
  DAYS.forEach(function(n,i){pb.innerHTML+='<button type="button" id="pill_'+i+'" class="gws-pill" onclick="toggleDay('+i+')">'+n+'</button>';});
  render();
}
</script></head><body onload="initial();">
<div id="TopBanner"></div><div id="Loading" class="popup_bg"></div>
<iframe name="hidden_frame" id="hidden_frame" width="0" height="0" frameborder="0"></iframe>
<form method="post" name="form" action="/start_apply.htm" target="hidden_frame">
<input type="hidden" name="current_page" value="guest-wifi-scheduler.asp">
<input type="hidden" name="next_page" value="guest-wifi-scheduler.asp">
<input type="hidden" name="action_mode" value="apply">
<input type="hidden" name="action_script" value="restart_guestwifisched">
<input type="hidden" name="action_wait" value="3">
<input type="hidden" name="amng_custom" id="amng_custom" value="">
<table class="content" align="center" cellpadding="0" cellspacing="0"><tr>
<td width="17">&nbsp;</td><td valign="top" width="202"><div id="mainMenu"></div><div id="subMenu"></div></td>
<td valign="top"><div id="tabMenu" class="submenuBlock"></div><div class="gws-wrap">
<div class="formfonttitle" style="margin:0;">Guest Wifi Scheduler</div>
<div class="gws-sub">Turn only the selected guest SSID off or on during scheduled windows (main 2.4 GHz and 5 GHz radios stay on).</div>
<div class="gws-top">
<div><span id="gws_clock" style="font-size:12px;color:#CBD5D9;margin-right:10px;"></span>
<select id="gws_slot" class="gws-select" onchange="render();"></select></div>
<div class="gws-icons">
<button type="button" title="Add Schedule" onclick="openModal();">+</button>
<button type="button" title="Toggle Grid / List" onclick="listView=!listView;render();">&#9776;</button>
</div></div>
<div id="gws_grid_box"></div><div id="gws_list_box" style="display:none;"></div>
<div class="gws-legend"><span><span class="gws-swatch"></span>Offtime Schedule</span><span><span class="gws-swatch on"></span>Ontime Schedule</span></div>
<div class="gws-actions">
<button type="button" class="gws-btn" onclick="clearSlot();">Clear all</button>
<div><button type="button" class="gws-btn" onclick="location.reload();">Cancel</button>
<button type="button" class="gws-btn" onclick="applySettings();">Apply</button></div>
</div></div></td></tr></table></form>
<div id="gws_modal_bg" class="gws-modal-bg"><div class="gws-modal">
<div class="gws-mhead"><span id="m_title">Offtime Schedule</span><span style="cursor:pointer;" onclick="closeModal();">&times;</span></div>
<div class="gws-row"><span>Schedule Type</span><select id="m_mode" onchange="syncPills();"><option value="off">Offtime Schedule</option><option value="on">Ontime Schedule</option></select></div>
<div class="gws-row"><span>Start Time</span><div><select id="m_sh"></select> : <select id="m_sm"></select></div></div>
<div class="gws-row"><span>End Time</span><div><select id="m_eh"></select> : <select id="m_em"></select></div></div>
<div class="gws-row"><label><input type="checkbox" id="m_allday"> All Day</label></div>
<div style="font-size:12px;margin-top:10px;">Schedule</div>
<div id="gws_pills" class="gws-days"></div>
<div style="text-align:right;"><button type="button" class="gws-btn" onclick="saveRule();">Finish</button></div>
</div></div><div id="footer"></div></body></html>
EOF
/jffs/addons/guest-wifi-scheduler/guest-wifi-scheduler.sh mount && cru l | grep GWS_


