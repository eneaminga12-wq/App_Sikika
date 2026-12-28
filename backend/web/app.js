'use strict';
const $=id=>document.getElementById(id), all=s=>[...document.querySelectorAll(s)];
const icons={
hand:'<path d="M8 13V5a1.5 1.5 0 0 1 3 0v6-8a1.5 1.5 0 0 1 3 0v8-6a1.5 1.5 0 0 1 3 0v8-4a1.5 1.5 0 0 1 3 0v6a7 7 0 0 1-7 7h-1a7 7 0 0 1-6-3l-3-4a1.7 1.7 0 0 1 2.5-2.2L8 15"/>',
message:'<path d="M20 11.5a8.4 8.4 0 0 1-8.7 8.1 9 9 0 0 1-3.5-.7L4 20l1.2-3.7A7.7 7.7 0 0 1 3 11c0-4.6 4-8.2 8.5-8.2S20 6.3 20 11.5Z"/><path d="M8 10h8M8 14h5"/>',
chat:'<path d="M21 11a8 8 0 0 1-8 8H4l2-4a8 8 0 1 1 15-4Z"/><path d="M8 11h8"/>',
layers:'<path d="m12 3 9 5-9 5-9-5 9-5ZM3 12l9 5 9-5M3 16l9 5 9-5"/>',
history:'<path d="M3 12a9 9 0 1 0 3-6.7L3 8m0-5v5h5M12 7v5l3 2"/>',
settings:'<circle cx="12" cy="12" r="3"/><path d="m10 3-.6 2.3-2.1 1.2-2.3-.6-2 3.5 1.7 1.7v2.4L3 15.2l2 3.5 2.3-.6 2.1 1.2L10 22h4l.6-2.7 2.1-1.2 2.3.6 2-3.5-1.7-1.7v-2.4L21 9.4l-2-3.5-2.3.6-2.1-1.2L14 3z"/>',
help:'<circle cx="12" cy="12" r="9"/><path d="M9.2 9a2.8 2.8 0 1 1 4.5 2.2c-1 .7-1.7 1.2-1.7 2.8M12 17h.01"/>',
menu:'<path d="M4 6h16M4 12h16M4 18h16"/>',
globe:'<circle cx="12" cy="12" r="9"/><ellipse cx="12" cy="12" rx="4" ry="9"/><path d="M3 12h18"/>',
chevron:'<path d="m6 9 6 6 6-6"/>',
user:'<circle cx="12" cy="8" r="4"/><path d="M4 21v-2a7 7 0 0 1 16 0v2"/>',
users:'<circle cx="9" cy="8" r="3"/><path d="M3 20v-2a6 6 0 0 1 12 0v2M16 5a3 3 0 0 1 0 6m1 3a5 5 0 0 1 4 5v1"/>',
stethoscope:'<path d="M5 3v5a5 5 0 0 0 10 0V3M3 3h4m6 0h4M10 13v3a5 5 0 0 0 10 0v-2"/><circle cx="20" cy="11" r="2"/>',
plus:'<path d="M12 5v14M5 12h14"/>',
info:'<circle cx="12" cy="12" r="9"/><path d="M12 11v5m0-8h.01"/>',
camera:'<path d="M4 6h4l2-3h4l2 3h4a2 2 0 0 1 2 2v11a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2Z"/><circle cx="12" cy="13" r="4"/>',
video:'<rect x="3" y="5" width="13" height="14" rx="2"/><path d="m16 10 5-3v10l-5-3"/>',
scan:'<path d="M8 3H3v5m13-5h5v5M3 16v5h5m13-5v5h-5M7 12h10"/>',
lock:'<rect x="5" y="10" width="14" height="11" rx="2"/><path d="M8 10V7a4 4 0 0 1 8 0v3m-4 5v2"/>',
translate:'<path d="M3 5h12M9 3v2M6 9a13 13 0 0 0 8 7M12 5c-1 5-4 9-9 12m11 5 4-10 4 10m-7-3h6"/>',
volume:'<path d="M3 9v6h4l5 4V5L7 9H3Zm13-1a6 6 0 0 1 0 8m3-11a10 10 0 0 1 0 14"/>',
send:'<path d="m3 11 18-8-8 18-3-7-7-3Zm7 3 11-11"/>',
mic:'<rect x="9" y="3" width="6" height="12" rx="3"/><path d="M5 11a7 7 0 0 0 14 0M12 18v4m-4 0h8"/>',
grid:'<rect x="3" y="3" width="7" height="7" rx="1"/><rect x="14" y="3" width="7" height="7" rx="1"/><rect x="3" y="14" width="7" height="7" rx="1"/><rect x="14" y="14" width="7" height="7" rx="1"/>',
check:'<path d="m4 12 5 5L20 6"/>',
chart:'<path d="M3 3v18h18M7 17v-5m5 5V7m5 10V4"/>',
upload:'<path d="M12 16V3m-5 5 5-5 5 5M4 15v5a1 1 0 0 0 1 1h14a1 1 0 0 0 1-1v-5"/>',
download:'<path d="M12 3v13m-5-5 5 5 5-5M4 16v4a1 1 0 0 0 1 1h14a1 1 0 0 0 1-1v-4"/>',
trash:'<path d="M3 6h18M9 6V3h6v3m-10 0 1 15h12l1-15M10 10v7m4-7v7"/>',
water:'<path d="M12 3c3 4 7 8 7 12a7 7 0 0 1-14 0c0-4 4-8 7-12Z"/>',
heart:'<path d="M20 8c0-5-6-6-8-2-2-4-8-3-8 2 0 5 8 11 8 11s8-6 8-11Z"/><path d="M7 12h3l1-3 2 5 1-2h3"/>',
alert:'<path d="M12 3 2 21h20L12 3Zm0 6v5m0 3h.01"/>',
cross:'<path d="m6 6 12 12M18 6 6 18"/>',
stop:'<rect x="5" y="5" width="14" height="14" rx="2"/>',
pill:'<path d="M5 19a5 5 0 0 1 0-7l7-7a5 5 0 1 1 7 7l-7 7a5 5 0 0 1-7 0Zm3-10 7 7"/>'
};
function icon(name){return '<svg viewBox="0 0 24 24" aria-hidden="true">'+(icons[name]||icons.info)+'</svg>'}
function renderIcons(root=document){root.querySelectorAll('[data-icon]').forEach(el=>el.innerHTML=icon(el.dataset.icon))}
renderIcons();
const state={token:'',data:null,lang:'en',page:'communicate',role:'patient',messages:[],stream:null,streamPage:null,busy:false,evaluation:null,recognition:null};
let timer;
function toast(text){$('toast').textContent=text;$('toast').hidden=false;clearTimeout(timer);timer=setTimeout(()=>$('toast').hidden=true,4500)}
function tr(en,sw){return state.lang==='sw'?sw:en}
function el(tag,text,cls){const e=document.createElement(tag);if(text!==undefined)e.textContent=text;if(cls)e.className=cls;return e}
function result(title,detail,kind=''){$('result').className='output-result'+(kind?' '+kind:'');$('resultTitle').textContent=title;$('resultDetail').textContent=detail}
function setDraft(text){$('draft').value=String(text).slice(0,300);updateDraft()}
function updateDraft(){$('count').textContent=$('draft').value.length+' / 300';$('speak').disabled=$('send').disabled=!$('draft').value.trim()}
$('draft').oninput=updateDraft;
$('spell').onchange=()=> $('spellActions').hidden=!$('spell').checked;
$('spaceLetter').onclick=()=>setDraft($('draft').value+' ');
$('deleteLetter').onclick=()=>setDraft(Array.from($('draft').value).slice(0,-1).join(''));
function trained(){return state.data?.trained&&!state.data?.stale}
function ready(){return !!state.data?.detector_ready}
async function request(path,{method='GET',body}={}){
 const controller=new AbortController();const timeout=setTimeout(()=>controller.abort(),method==='POST'?150000:15000);
 try{const res=await fetch(path,{method,headers:{'X-Sikika-Token':state.token},body,signal:controller.signal});const data=await res.json();if(!res.ok)throw new Error(typeof data.detail==='string'?data.detail:'Request failed ('+res.status+')');return data}
 catch(e){if(e.name==='AbortError')throw new Error('Request timed out. Refresh before retrying.');throw e}
 finally{clearTimeout(timeout)}
}
function setBusy(b){state.busy=b;renderStatus()}
async function refresh(quiet=false){if(!state.token)return;try{state.data=await request('/api/status');$('connectionStatus').textContent='Connected · '+(ready()?'MediaPipe ready':'Detector unavailable');renderStatus()}catch(e){state.data=null;$('connectionStatus').textContent=e.message;renderStatus();if(!quiet)toast(e.message)}}
$('connect').onclick=async()=>{const token=$('token').value.trim();if(!token){toast('Enter local API token.');return}state.token=token;setBusy(true);await refresh();setBusy(false);if(state.data){$('feedback').textContent=ready()?'Detector ready. Choose a label and provide varied examples.':'MediaPipe unavailable. Run backend setup.';toast('Backend connected.');}};
$('refreshTraining').onclick=()=>refresh();
function navigate(page){if(!['communicate','training','history','settings'].includes(page))page='communicate';if(state.page!==page)stopCamera();state.page=page;all('.page').forEach(x=>x.hidden=x.id!==page);all('.nav').forEach(x=>x.classList.toggle('active',x.dataset.page===page));$('crumb').textContent=document.querySelector('.nav[data-page="'+page+'"]').textContent.trim();$('sidebar').classList.remove('open');history.replaceState(null,'','#/'+page);window.scrollTo(0,0);if(page==='training'&&state.token&&!state.busy)refresh(true)}
all('.nav').forEach(x=>x.onclick=()=>navigate(x.dataset.page));
$('menu').onclick=()=>$('sidebar').classList.toggle('open');
$('connectLink').onclick=()=>navigate(state.data?'training':'settings');
$('historyLink').onclick=()=>navigate('history');
window.addEventListener('hashchange',()=>navigate(location.hash.replace(/^#\/?/,'')));
const phrasesPatient=[['water','I need water','Nahitaji maji'],['heart','I am in pain','Nina maumivu'],['hand','I need help','Nahitaji msaada'],['stethoscope','I need a doctor','Nahitaji daktari'],['check','Yes','Ndiyo'],['cross','No','Hapana'],['pill','I need my medicine','Nahitaji dawa yangu'],['alert','I need urgent help','Nahitaji msaada wa haraka']];
const phrasesWorker=[['message','How can I help you?','Ninaweza kukusaidiaje?'],['heart','Where does it hurt?','Unaumwa wapi?'],['water','Would you like water?','Unahitaji maji?'],['check','Do you understand?','Unaelewa?'],['stop','Please wait','Tafadhali subiri'],['hand','I will call an interpreter','Nitamwita mkalimani']];
function renderPhrases(){$('phrases').replaceChildren();for(let [i,en,sw] of state.role==='patient'?phrasesPatient:phrasesWorker){let b=el('button',undefined,'phrase'),ic=el('span',undefined,'phrase-icon');ic.innerHTML=icon(i);b.append(ic,el('span',tr(en,sw)));b.onclick=()=>{setDraft(tr(en,sw));result(tr('Phrase selected','Sentensi imechaguliwa'),tr('Review and confirm.','Hakiki na thibitisha.'));$('draft').focus()};$('phrases').append(b)}}
function language(lang){state.lang=lang;$('lang').textContent=lang==='sw'?'Kiswahili':'English';$('languageSelect').value=lang;$('phraseLang').textContent=lang==='sw'?'KISWAHILI':'ENGLISH';document.documentElement.lang=lang;all('[data-en]').forEach(x=>x.textContent=x.dataset[lang]);$('draft').placeholder=tr('Type or edit a message…','Andika au hariri ujumbe…');renderPhrases();renderMessages();renderStatus();}
$('language').onclick=()=>language(state.lang==='en'?'sw':'en');$('languageSelect').onchange=e=>language(e.target.value);
$('largeText').onchange=e=>document.documentElement.classList.toggle('large-text',e.target.checked);$('contrast').onchange=e=>document.documentElement.classList.toggle('high-contrast',e.target.checked);
all('.role-choice').forEach(b=>b.onclick=()=>{state.role=b.dataset.role;all('.role-choice').forEach(x=>x.classList.toggle('selected',x===b));renderPhrases()});
function renderMessages(){for(const key of ['messages','allMessages']){let box=$(key);box.replaceChildren();if(!state.messages.length){box.append(el('div',tr('No confirmed messages yet.','Hakuna ujumbe uliothibitishwa bado.'),'empty'));continue}for(let m of key==='messages'?state.messages.slice(-5):state.messages){const row=el('div',undefined,'chat-msg'),av=el('div',undefined,'avatar');av.innerHTML=icon(m.role==='patient'?'user':'stethoscope');let msg=el('div');msg.append(el('b',m.role==='patient'?tr('Patient','Mgonjwa'):tr('Healthcare worker','Mhudumu wa afya')),el('p',m.text));let time=el('time',m.time.toLocaleTimeString([], {hour:'2-digit',minute:'2-digit'}));let b=el('button',undefined,'icon-btn');b.setAttribute('aria-label','Read aloud');b.innerHTML=icon('volume');b.onclick=()=>speak(m.text,m.lang);row.append(av,msg,time,b);box.append(row)}}}
$('send').onclick=()=>{if(!$('draft').value.trim())return;state.messages.push({role:state.role,text:$('draft').value.trim(),lang:state.lang,time:new Date()});setDraft('');result('Waiting for a message','Recognize a trained sign or type a message below.');renderMessages();toast(tr('Message confirmed.','Ujumbe umethibitishwa.'))};
$('clearDraft').onclick=()=>{setDraft('');result('Waiting for a message','Recognize a trained sign or type a message below.')};
function clearSession(){if(state.messages.length&&!confirm('Clear this local conversation?'))return;state.messages=[];setDraft('');renderMessages();result('Waiting for a message','Recognize a trained sign or type a message below.')}
$('clearSession').onclick=clearSession;$('historyClear').onclick=clearSession;
function speak(text,lang){if(!('speechSynthesis'in window)){toast('Speech output unavailable.');return}let u=new SpeechSynthesisUtterance(text);u.lang=lang==='sw'?'sw-TZ':'en-US';let v=speechSynthesis.getVoices().find(v=>v.lang.toLowerCase().startsWith(lang));if(lang==='sw'&&!v){toast('No Kiswahili voice is installed.');return}if(v)u.voice=v;speechSynthesis.cancel();speechSynthesis.speak(u)}
$('speak').onclick=()=>speak($('draft').value,state.lang);
$('dictate').onclick=()=>{const R=window.SpeechRecognition||window.webkitSpeechRecognition;if(!R){toast('Voice input unavailable; type a message.');return}if(!confirm('Your speech provider may transmit audio. Use only non-sensitive demonstration content. Continue?'))return;const r=new R();r.lang=state.lang==='sw'?'sw-TZ':'en-US';r.onresult=e=>{setDraft(e.results[0][0].transcript);result('Voice captured','Review the transcription.')};r.onerror=()=>toast('Speech recognition unavailable.');try{r.start();toast('Listening…')}catch(e){toast(e.message)}};
let requestId=0;
function stopCamera(){requestId++;if(state.stream)state.stream.getTracks().forEach(t=>t.stop());state.stream=null;state.streamPage=null;for(let id of ['camera','trainCamera'])$(id).srcObject=null;renderStatus()}
async function toggleCamera(page){if(state.streamPage===page){stopCamera();return}stopCamera();const rid=++requestId;try{if(!navigator.mediaDevices?.getUserMedia)throw Error('Camera access requires localhost or HTTPS.');const stream=await navigator.mediaDevices.getUserMedia({video:{facingMode:'user',width:{ideal:640},height:{ideal:480}},audio:false});if(rid!==requestId||page!==state.page){stream.getTracks().forEach(t=>t.stop());return}state.stream=stream;state.streamPage=page;const v=$(page==='training'?'trainCamera':'camera');v.srcObject=stream;await v.play();stream.getTracks().forEach(t=>t.onended=()=>{if(state.stream===stream)stopCamera()});renderStatus()}catch(e){if(rid===requestId){stopCamera();toast('Camera access failed: '+e.message)}}}
$('startCamera').onclick=()=>toggleCamera('communicate');$('trainCameraButton').onclick=()=>toggleCamera('training');window.addEventListener('pagehide',stopCamera);
function capture(video){return new Promise((resolve,reject)=>{if(!video.videoWidth||!video.videoHeight){reject(new Error('Wait for the camera to load.'));return}let canvas=document.createElement('canvas');canvas.width=video.videoWidth;canvas.height=video.videoHeight;canvas.getContext('2d').drawImage(video,0,0);canvas.toBlob(b=>b?resolve(b):reject(new Error('Could not capture photo.')),'image/jpeg',.9)})}
function fileForm(image,fields){const f=new FormData();f.append('image',image,image.name||'sign.jpg');for(let [k,v] of Object.entries(fields))f.append(k,v);return f}
function predConsent(){return confirm('Send this consenting signer’s image to your local Python server for recognition? Do not use real patient data.')}
async function predict(image){setBusy(true);result('Processing sign…','MediaPipe is extracting hand landmarks.');try{let p=await request('/api/ai/predict',{method:'POST',body:fileForm(image,{consent:'true'})});if(p.recognized){let text=state.lang==='sw'?p.text_sw:p.text_en;setDraft($('spell').checked&&/^[A-Z]$/.test(text)?$('draft').value+text:text);result(text,'Experimental match. Edit and confirm it below.','predicted')}else{result('Sign not recognized',p.message|| (p.reason==='model_stale'?'Training data changed. Retrain first.':'No suggestion added. Try again or type.'),'unknown');await refresh(true)}}catch(e){result('Unable to recognize',e.message,'unknown')}finally{setBusy(false)}}
$('recognize').onclick=async()=>{if(!predConsent())return;try{await predict(await capture($('camera')))}catch(e){toast(e.message)}};
$('recognizeFile').onclick=()=>{if(predConsent())$('predInput').click()};
$('predInput').onchange=async e=>{let f=e.target.files[0];if(f)await predict(f);e.target.value=''};
for(let label of [...'ABCDEFGHIJKLMNOPQRSTUVWXYZ','HELP','YES','NO','WATER','PAIN','DOCTOR','MEDICINE','EMERGENCY','STOP','FOOD','TOILET','THANK YOU','CUSTOM']){let o=el('option',label==='CUSTOM'?'Custom label…':label);o.value=label;$('label').append(o)}
$('label').onchange=()=>$('customWrap').hidden=$('label').value!=='CUSTOM';
$('consent').onchange=renderStatus;
function collectFields(){let label=($('label').value==='CUSTOM'?$('custom').value:$('label').value).trim().toUpperCase(),person=$('person').value.trim();if(!label||person.length<2)throw Error('Enter a label and anonymous participant code.');if(!$('consent').checked)throw Error('Consent is required.');return {label,participant:person,split:$('split').value,consent:'true'}}
async function collectImages(images){let fields;try{fields=collectFields()}catch(e){toast(e.message);return}setBusy(true);let ok=0,errors=[];for(let image of images){try{await request('/api/training/sample',{method:'POST',body:fileForm(image,fields)});ok++}catch(e){errors.push(e.message)}}$('feedback').textContent=ok+' sample(s) saved.'+(errors.length?' '+errors.length+' skipped: '+errors[0]:' Vary the next pose.');state.evaluation=null;await refresh(true);setBusy(false)}
$('captureSample').onclick=async()=>{try{await collectImages([await capture($('trainCamera'))])}catch(e){toast(e.message)}};
$('uploadSamples').onclick=()=>{try{collectFields();$('samplesInput').click()}catch(e){toast(e.message)}};
$('samplesInput').onchange=async e=>{if(e.target.files.length)await collectImages([...e.target.files]);e.target.value=''};
async function modelAction(evaluate){setBusy(true);$('feedback').textContent=evaluate?'Evaluating unseen examples…':'Training the Random Forest…';try{let response=await request(evaluate?'/api/training/evaluate':'/api/training/train',{method:'POST'});state.evaluation=evaluate?response:null;await refresh(true);$('feedback').textContent=evaluate?'Evaluation complete.':'Model trained. Use independent test examples.';toast($('feedback').textContent)}catch(e){$('feedback').textContent=e.message;toast(e.message)}finally{setBusy(false)}}
$('train').onclick=()=>modelAction(false);$('evaluate').onclick=()=>modelAction(true);
$('export').onclick=async()=>{try{let data=await request('/api/training/export');const b=new Blob([JSON.stringify(data,null,2)],{type:'application/json'}),url=URL.createObjectURL(b),a=document.createElement('a');a.href=url;a.download='sikika-landmarks.json';a.click();setTimeout(()=>URL.revokeObjectURL(url),1000)}catch(e){toast(e.message)}};
function renderStatus(){const s=state.data;const cam=state.streamPage==='communicate',tc=state.streamPage==='training';
 $('connectionBadge').textContent=s?'Connected':'Not connected';$('connectionBadge').className='pill '+(s?'on':'neutral');
 $('modelNotice').textContent=!s?'AI backend not connected':!ready()?'MediaPipe detector unavailable':trained()?'Experimental AI ready':s.stale?'Model needs retraining':'AI recognition not trained yet';
 $('modelDetail').textContent=!s?'Connect the Python backend. Manual communication remains available.':!ready()?'Run backend setup to install the detector.':trained()?'Use one trained static sign and review each suggested match.':'Collect verified samples and train the model, or use text.';
 $('connectLink').textContent=s?'Open training':'Connect';$('cameraBadge').textContent=cam?'Camera on':'Camera off';$('cameraBadge').className='pill '+(cam?'on':'neutral');
 $('camPanel').classList.toggle('live',cam);$('cameraGuide').hidden=!cam;$('startCamera').textContent=cam?'Stop camera':'Start camera';$('trainCamPanel').classList.toggle('live',tc);$('trainGuide').hidden=!tc;$('trainCameraButton').textContent=tc?'Stop camera':'Start camera';
 $('recognize').disabled=!cam||!trained()||!ready()||state.busy;$('recognizeFile').disabled=!trained()||!ready()||state.busy;
 $('captureSample').disabled=!tc||!ready()||!$('consent').checked||state.busy;$('uploadSamples').disabled=!ready()||!$('consent').checked||state.busy;
 $('trainCount').textContent=s?.train_count??0;$('testCount').textContent=s?.test_count??0;$('trainedCount').textContent=s?.trained_labels?.length??0;$('accuracy').textContent=state.evaluation?Math.round(state.evaluation.accuracy*100)+'%':'—';
 $('modelBadge').textContent=trained()?'Trained · experimental':s?.stale?'Retrain required':'Not trained';$('modelBadge').className='pill '+(trained()?'on':'neutral');
 const rows=s?.labels||[],trainLabels=rows.filter(x=>x.train>0);$('dataset').replaceChildren();if(!rows.length)$('dataset').append(el('div','No samples collected.','empty'));for(let r of rows){let row=el('div',undefined,'data-row');row.append(el('b',r.label),el('span',r.train+' train · '+r.test+' test','counts'));$('dataset').append(row)}
 $('train').disabled=!ready()||state.busy||trainLabels.length<2||trainLabels.some(x=>x.train<(s?.min_per_label||5));$('evaluate').disabled=!trained()||state.busy||!(s?.test_count>0);$('export').disabled=!s||(!(s.train_count+s.test_count))||state.busy;$('connect').disabled=state.busy;
 let e=$('evalResult');e.hidden=!state.evaluation;e.replaceChildren();if(state.evaluation){const v=state.evaluation;e.append(el('strong',v.correct+' / '+v.total+' correct'),el('p',v.rejected+' rejected. '+v.test_participants+' test participants; not clinical accuracy.'));for(let [a,guesses] of Object.entries(v.matrix))e.append(el('p',a+': '+Object.entries(guesses).map(([k,n])=>k+' '+n).join(' · ')))}
}
renderStatus();renderPhrases();renderMessages();navigate(location.hash.replace(/^#\/?/,'')||'communicate');updateDraft();
