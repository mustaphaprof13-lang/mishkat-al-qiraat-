(() => {
  const start = document.getElementById('start');
  const stop = document.getElementById('stop');
  const reset = document.getElementById('reset');
  const status = document.getElementById('status');
  const timer = document.getElementById('timer');
  const playback = document.getElementById('playback');
  let recorder = null;
  let stream = null;
  let chunks = [];
  let audioUrl = null;
  let startedAt = 0;
  let elapsed = 0;
  let interval = null;

  const timeText = (ms) => {
    const seconds = Math.floor(ms / 1000);
    return String(Math.floor(seconds / 60)).padStart(2, '0') + ':' + String(seconds % 60).padStart(2, '0');
  };
  const setStatus = (message, state = 'idle') => {
    status.textContent = message;
    status.dataset.state = state;
  };
  const releaseStream = () => {
    if (stream) stream.getTracks().forEach(track => track.stop());
    stream = null;
  };
  const clearAudioUrl = () => {
    if (audioUrl) URL.revokeObjectURL(audioUrl);
    audioUrl = null;
  };

  start.addEventListener('click', async () => {
    if (!navigator.mediaDevices?.getUserMedia || !window.MediaRecorder) {
      setStatus('هذا المتصفح لا يدعم التسجيل المطلوب. جرّب متصفحاً حديثاً واتصالاً آمناً HTTPS.');
      return;
    }
    try {
      stream = await navigator.mediaDevices.getUserMedia({ audio: true });
      const mime = ['audio/webm;codecs=opus', 'audio/webm', 'audio/mp4'].find(type => MediaRecorder.isTypeSupported(type));
      recorder = new MediaRecorder(stream, mime ? { mimeType: mime } : undefined);
      chunks = [];
      recorder.addEventListener('dataavailable', event => {
        if (event.data && event.data.size) chunks.push(event.data);
      });
      recorder.addEventListener('stop', () => {
        releaseStream();
        if (!chunks.length) {
          setStatus('لم يصل تسجيل صوتي. تحقق من الميكروفون ثم أعد المحاولة.');
          return;
        }
        const blob = new Blob(chunks, { type: recorder.mimeType || 'audio/webm' });
        clearAudioUrl();
        audioUrl = URL.createObjectURL(blob);
        playback.src = audioUrl;
        playback.hidden = false;
        reset.disabled = false;
        const download = document.createElement('a');
        download.href = audioUrl;
        download.download = 'mishkat-recitation.' + (blob.type.includes('mp4') ? 'mp4' : 'webm');
        download.textContent = 'تنزيل التسجيل';
        download.className = 'text-link';
        download.id = 'downloadRecording';
        document.getElementById('downloadRecording')?.remove();
        document.querySelector('.lab-actions').after(download);
        setStatus('اكتمل التسجيل. استمع إليه أو نزّله لمراجعته مع شيخك.');
      }, { once: true });
      recorder.start();
      startedAt = Date.now() - elapsed;
      interval = window.setInterval(() => {
        elapsed = Date.now() - startedAt;
        timer.textContent = timeText(elapsed);
      }, 250);
      start.disabled = true;
      stop.disabled = false;
      reset.disabled = true;
      playback.hidden = true;
      setStatus('التسجيل جارٍ. اضغط «إيقاف التسجيل» عند الانتهاء.', 'recording');
    } catch (error) {
      releaseStream();
      const message = error?.name === 'NotAllowedError'
        ? 'لم يُسمح باستخدام الميكروفون. غيّر إذن الميكروفون من إعدادات المتصفح ثم أعد المحاولة.'
        : 'تعذر بدء التسجيل. تحقق من الميكروفون ومن أن الصفحة تعمل عبر HTTPS.';
      setStatus(message);
    }
  });

  stop.addEventListener('click', () => {
    if (recorder && recorder.state !== 'inactive') recorder.stop();
    if (interval) window.clearInterval(interval);
    interval = null;
    start.disabled = false;
    stop.disabled = true;
  });

  reset.addEventListener('click', () => {
    if (recorder && recorder.state !== 'inactive') recorder.stop();
    if (interval) window.clearInterval(interval);
    interval = null;
    releaseStream();
    clearAudioUrl();
    chunks = [];
    elapsed = 0;
    timer.textContent = '00:00';
    playback.pause();
    playback.removeAttribute('src');
    playback.load();
    playback.hidden = true;
    document.getElementById('downloadRecording')?.remove();
    start.disabled = false;
    stop.disabled = true;
    reset.disabled = true;
    setStatus('مُسح التسجيل من جلسة المتصفح. يمكنك بدء تسجيل جديد.');
  });

  window.addEventListener('pagehide', () => {
    if (interval) window.clearInterval(interval);
    releaseStream();
    clearAudioUrl();
  });
  document.getElementById('year').textContent = new Date().getFullYear();
})();