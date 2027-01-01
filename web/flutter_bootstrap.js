{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load({
  config: {
    hostElement: document.getElementById('calendar'),
    canvasKitBaseUrl: new URL('canvaskit/', document.baseURI).href,
    canvasKitVariant: 'full',
  },
});

if ('serviceWorker' in navigator) {
  navigator.serviceWorker.register(new URL('offline.js', document.baseURI), {
    updateViaCache: 'none',
  }).then(reg => {
    // No interrumpir enlaces de recuperación ni recargar otras pestañas.
    if (new URL(location.href).searchParams.has('recuperar')) return;
    let requested = false;
    let postponed = null;
    const offer = () => {
      if (reg.waiting === postponed || !reg.waiting || !navigator.serviceWorker.controller ||
          document.getElementById('calendar-update')) return;
      const box = document.createElement('aside');
      box.id = 'calendar-update';
      box.setAttribute('role','status');
      box.setAttribute('aria-label', 'Nueva versión de Calendario');
      box.style.cssText = 'position:fixed;z-index:2147483647;bottom:calc(12px + env(safe-area-inset-bottom));left:50%;transform:translateX(-50%);width:min(88vw,400px);background:#242424;color:white;padding:12px;border-radius:16px;box-shadow:0 4px 18px #0005;font:16px system-ui;text-align:center';
      const text = document.createElement('div');
      text.textContent = 'Hay una actualización de Calendario';
      box.append(text);
      const button = (label, action) => {
        const b = document.createElement('button');
        b.textContent = label;
        b.style.cssText = 'margin:8px 4px 0;padding:0 14px;min-height:44px;background:#ffab40;color:#241900;border:none;border-radius:24px;font:inherit';
        b.onclick = action;
        box.append(b);
      };
      button('Más tarde', () => { postponed = reg.waiting; box.remove(); });
      button('Actualizar', () => {
        if (!reg.waiting) { box.remove(); return; }
        if (globalThis.calendarEditDepth > 0) {
          text.textContent = 'Guarda o cierra la edición antes de actualizar.';
          return;
        }
        if (!confirm('Calendario se volverá a abrir. ¿Has guardado los cambios pendientes?')) return;
        requested = true;
        reg.waiting.postMessage('apply-calendar-update');
      });
      document.body.append(box);
    };
    navigator.serviceWorker.addEventListener('message', e => {
      if (e.data === 'calendar-other-tabs') {
        requested = false;
        alert('Cierra las otras ventanas de Calendario y vuelve a pulsar Actualizar.');
      }
    });
    navigator.serviceWorker.addEventListener('controllerchange', () => {
      document.getElementById('calendar-update')?.remove();
      if (requested) location.reload();
    });
    const observe = worker => worker?.addEventListener('statechange', () => {
      if (worker.state === 'installed') setTimeout(offer, 0);
    });
    reg.addEventListener('updatefound', () => observe(reg.installing));
    let lastCheck = Date.now();
    const check = () => {
      if (document.visibilityState !== 'visible') return;
      if (reg.waiting) offer();
      if (!navigator.onLine || Date.now() - lastCheck < 15 * 60 * 1000) return;
      lastCheck = Date.now();
      reg.update().catch(() => { /* Reintentar al volver con conexión. */ });
    };
    document.addEventListener('visibilitychange', check);
    window.addEventListener('online', check);
    window.addEventListener('pageshow', check);
    observe(reg.installing);
    offer();
  }).catch(error => console.warn('Modo sin conexión no disponible', error));
}

// El permiso solo se pide tras pulsar Activar en Ajustes.
async function plannerDevice(action,sub,endpoint,token,apikey,times=null){
  if (!token || !apikey || !sub) return false;
  const response=await fetch(endpoint,{method:'POST',credentials:'omit',redirect:'error',
    headers:{'Content-Type':'application/json',apikey,Authorization:'Bearer '+token},
    body:JSON.stringify({action,subscription:sub.toJSON(),times}),signal:AbortSignal.timeout(12000)});
  if(!response.ok) throw Error();
  return await response.json()===true;
}
window.calendarPush = async (action, endpoint, key,token,apikey) => {
  if (!('serviceWorker' in navigator) || !window.PushManager || !window.Notification)
    return 'unsupported';
  if (!endpoint.startsWith('https://') || !key) return 'disabled';
  try {
    if (action === 'enable' && await Notification.requestPermission() !== 'granted')
      return 'denied';
    const reg = await navigator.serviceWorker.getRegistration(document.baseURI);
    if (!reg?.active || !reg.pushManager) return 'unsupported';
    let sub = await reg.pushManager.getSubscription();
    if (action === 'status') return sub && (!apikey || await plannerDevice(action,sub,endpoint,token,apikey)) ? 'on' : 'off';
    const send = async method => {
      if(apikey){
        if(!await plannerDevice(action,sub,endpoint,token,apikey)) throw Error();
        return;
      }
      const response = await fetch(endpoint,{method,headers:{'Content-Type':'application/json'},
        body: JSON.stringify(sub), credentials:'omit',redirect:'error',signal:AbortSignal.timeout(12000)});
      if (!response.ok) throw Error();
    };
    if (action === 'disable') {
      if (sub) {
        try { await send('DELETE'); } finally { await sub.unsubscribe(); }
      }
      return 'off';
    }
    if (action !== 'enable') return 'error';
    sub ??= await reg.pushManager.subscribe({userVisibleOnly:true, applicationServerKey:key});
    try { await send('POST'); }
    catch (e) { await sub.unsubscribe(); throw e; }
    return 'on';
  } catch { return 'error'; }
};

window.calendarSchedule = async (endpoint, times,token,apikey) => {
  const registration = await navigator.serviceWorker.getRegistration(document.baseURI);
  const sub = await registration?.pushManager.getSubscription();
  return plannerDevice('schedule',sub,endpoint,token,apikey,times);
};

window.calendarGoogleReady = () => new Promise((resolve,reject)=>{
  if(window.google?.accounts?.oauth2){resolve(true);return;}
  const sdk=document.createElement('script');
  sdk.src='https://accounts.google.com/gsi/client';
  sdk.async=true;
  sdk.onload=()=>resolve(true);
  sdk.onerror=()=>reject(Error('Google'));
  document.head.appendChild(sdk);
});
window.calendarGoogleAccess = (id,scope) => new Promise((resolve,reject)=>{
  window.google.accounts.oauth2.initTokenClient({
    client_id:id,scope,include_granted_scopes:false,
    callback:r=>r.access_token?resolve(r.access_token):reject(Error('Acceso denegado')),
    error_callback:()=>reject(Error('Google'))
  }).requestAccessToken();
});
