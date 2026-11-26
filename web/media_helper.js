(() => {
  let activeRecorder = null;
  let activeStream = null;
  let recordedChunks = [];

  function cleanupStream() {
    if (activeStream) {
      try {
        activeStream.getTracks().forEach((t) => t.stop());
      } catch (_) {}
      activeStream = null;
    }
    activeRecorder = null;
  }

  function mapMicError(err) {
    const name = err && err.name ? String(err.name) : '';
    if (name === 'NotAllowedError' || name === 'PermissionDeniedError') {
      return 'Izin mikrofon ditolak browser. Aktifkan izin mikrofon di ikon gembok address bar ya.';
    }
    if (name === 'NotFoundError' || name === 'DevicesNotFoundError') {
      return 'Mikrofon tidak ditemukan. Pastikan mic tersambung ke perangkatmu.';
    }
    if (name === 'NotReadableError' || name === 'TrackStartError') {
      return 'Mikrofon sedang dipakai aplikasi lain. Tutup aplikasi lain lalu coba lagi.';
    }
    if (!window.isSecureContext) {
      return 'Mikrofon butuh koneksi aman (localhost atau HTTPS).';
    }
    return 'Gagal mengakses mikrofon browser.';
  }

  window.budgetinMedia = {
    supportsAudioRecorder() {
      return !!(
        navigator.mediaDevices &&
        typeof navigator.mediaDevices.getUserMedia === 'function' &&
        typeof window.MediaRecorder === 'function'
      );
    },

    async startAudioRecording() {
      try {
        cleanupStream();
        recordedChunks = [];
        const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
        activeStream = stream;

        const mimeCandidates = [
          'audio/webm;codecs=opus',
          'audio/webm',
          'audio/mp4',
          'audio/ogg;codecs=opus',
        ];
        let chosenMime = '';
        for (const m of mimeCandidates) {
          if (MediaRecorder.isTypeSupported && MediaRecorder.isTypeSupported(m)) {
            chosenMime = m;
            break;
          }
        }

        const recorder = chosenMime
          ? new MediaRecorder(stream, { mimeType: chosenMime })
          : new MediaRecorder(stream);
        activeRecorder = recorder;

        recorder.ondataavailable = (ev) => {
          if (ev.data && ev.data.size > 0) {
            recordedChunks.push(ev.data);
          }
        };
        recorder.start(250);
        return JSON.stringify({ ok: true });
      } catch (err) {
        cleanupStream();
        return JSON.stringify({ ok: false, error: mapMicError(err) });
      }
    },

    stopAudioRecording() {
      return new Promise((resolve) => {
        if (!activeRecorder) {
          cleanupStream();
          resolve(JSON.stringify({ ok: false, error: 'Rekaman belum dimulai.' }));
          return;
        }
        const recorder = activeRecorder;
        const fallbackMime = recorder.mimeType || 'audio/webm';

        recorder.onstop = () => {
          try {
            const blob = new Blob(recordedChunks, { type: fallbackMime });
            recordedChunks = [];
            cleanupStream();
            if (!blob || blob.size === 0) {
              resolve(JSON.stringify({ ok: false, error: 'Suara belum terekam. Coba ulangi lagi ya.' }));
              return;
            }
            const reader = new FileReader();
            reader.onload = () => {
              const dataUrl = typeof reader.result === 'string' ? reader.result : '';
              const comma = dataUrl.indexOf(',');
              if (comma < 0) {
                resolve(JSON.stringify({ ok: false, error: 'Gagal memproses audio rekaman.' }));
                return;
              }
              const header = dataUrl.slice(0, comma);
              const mimeMatch = header.match(/^data:([^;]+);base64$/i);
              const mimeType = mimeMatch ? mimeMatch[1] : fallbackMime.split(';')[0];
              const base64 = dataUrl.slice(comma + 1);
              resolve(JSON.stringify({ ok: true, mimeType, base64 }));
            };
            reader.onerror = () => {
              resolve(JSON.stringify({ ok: false, error: 'Gagal membaca hasil rekaman audio.' }));
            };
            reader.readAsDataURL(blob);
          } catch (_) {
            cleanupStream();
            resolve(JSON.stringify({ ok: false, error: 'Gagal memproses rekaman audio.' }));
          }
        };

        try {
          if (recorder.state !== 'inactive') {
            recorder.stop();
          } else {
            cleanupStream();
            resolve(JSON.stringify({ ok: false, error: 'Rekaman sudah berhenti.' }));
          }
        } catch (_) {
          cleanupStream();
          resolve(JSON.stringify({ ok: false, error: 'Gagal menghentikan rekaman.' }));
        }
      });
    },

    cancelAudioRecording() {
      recordedChunks = [];
      if (activeRecorder && activeRecorder.state !== 'inactive') {
        try {
          activeRecorder.onstop = null;
          activeRecorder.stop();
        } catch (_) {}
      }
      cleanupStream();
    },

    pickFile({ accept, capture, readAsText }) {
      return new Promise((resolve) => {
        const input = document.createElement('input');
        input.type = 'file';
        input.accept = accept || '*/*';
        input.style.position = 'fixed';
        input.style.left = '-9999px';
        input.style.top = '-9999px';
        input.style.opacity = '0';
        if (capture) {
          input.setAttribute('capture', capture);
        }

        let settled = false;
        const finish = (val) => {
          if (settled) return;
          settled = true;
          try {
            input.remove();
          } catch (_) {}
          resolve(val);
        };

        input.onchange = () => {
          const files = input.files;
          if (!files || files.length === 0) {
            finish(null);
            return;
          }
          const file = files[0];
          const reader = new FileReader();
          reader.onload = () => {
            const result = typeof reader.result === 'string' ? reader.result : '';
            if (!result) {
              finish(null);
              return;
            }
            if (readAsText) {
              finish(result);
            } else {
              finish(
                JSON.stringify({
                  fileName: file.name || 'gambar.png',
                  dataUrl: result,
                })
              );
            }
          };
          reader.onerror = () => finish(null);
          if (readAsText) {
            reader.readAsText(file);
          } else {
            reader.readAsDataURL(file);
          }
        };

        input.oncancel = () => finish(null);
        document.body.appendChild(input);
        input.click();
      });
    },
  };
})();
