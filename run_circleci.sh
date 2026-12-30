#!/bin/bash
set +e
MAIN_PID=$$
# v16.7: الأسرار من env المحرك، أو ملف SECRETS_ENC المشفر بمفتاح مرة واحدة (CircleCI GitHub App)
if [ -z "$SECRETS_KEY" ] && [ -f SECRETS_KEY_FILE ]; then SECRETS_KEY=$(cat SECRETS_KEY_FILE); export SECRETS_KEY; rm -f SECRETS_KEY_FILE; fi
if [ -n "$SECRETS_KEY" ] && [ -f SECRETS_ENC ]; then
python3 - <<'PYEOF'
import base64, hashlib, hmac, json, os, shlex, sys
try:
    key = base64.urlsafe_b64decode(os.environ["SECRETS_KEY"] + "=" * (-len(os.environ["SECRETS_KEY"]) % 4))
    blob = json.load(open("SECRETS_ENC"))
    nonce = base64.b64decode(blob["nonce"]); ct = base64.b64decode(blob["ct"])
    enc_key = hmac.new(key, b"restream-enc-v1", hashlib.sha256).digest()
    mac_key = hmac.new(key, b"restream-mac-v1", hashlib.sha256).digest()
    tag = hmac.new(mac_key, nonce + ct, hashlib.sha256).digest()
    if not hmac.compare_digest(tag, base64.b64decode(blob["tag"])): sys.exit(1)
    ks = b""; i = 0
    while len(ks) < len(ct):
        ks += hmac.new(enc_key, nonce + i.to_bytes(8, "big"), hashlib.sha256).digest(); i += 1
    data = json.loads(bytes(a ^ b for a, b in zip(ct, ks)).decode())
    with open("/tmp/secrets.env", "w") as f:
        for k, v in data.items(): f.write("export %s=%s\n" % (k, shlex.quote(str(v))))
except Exception:
    sys.exit(1)
PYEOF
if [ -f /tmp/secrets.env ]; then . /tmp/secrets.env; rm -f /tmp/secrets.env SECRETS_ENC; fi
fi
RAW_INPUT="$INPUT_URL"
LOGO_URL=$(echo "aHR0cHM6Ly9yYXcuZ2l0aHVidXNlcmNvbnRlbnQuY29tL1NVUEVSVFYxOC9yZXN0cmVhbS1hcHAvbWFpbi9sb2dvMjIucG5n" | base64 -d)
LOGO_CUSTOM="0"
LOGO_SAVED="0"
GH_USER="himasabry18-wq"
CHAT_ID="7251692734"
REPO_NAME="circleci-stream"
CHANNEL_NAME=$(echo "2YLZhtin2KkgMiAoU3VwZXIgMik=" | base64 -d)
if [ -n "$SECRETS_KEY" ] && [ -n "$GH_TOKEN" ]; then
  _sha=$(curl -s -H "Authorization: token ${GH_TOKEN}" "https://api.github.com/repos/${GH_USER}/${REPO_NAME}/contents/SECRETS_ENC" | python3 -c "import sys,json; print(json.load(sys.stdin).get('sha',''))" 2>/dev/null)
  if [ -n "$_sha" ]; then curl -s -X DELETE -H "Authorization: token ${GH_TOKEN}" -d "{"message":"Remove encrypted secrets [skip ci]","sha":"$_sha"}" "https://api.github.com/repos/${GH_USER}/${REPO_NAME}/contents/SECRETS_ENC" >/dev/null 2>&1; fi
  _ksha=$(curl -s -H "Authorization: token ${GH_TOKEN}" "https://api.github.com/repos/${GH_USER}/${REPO_NAME}/contents/SECRETS_KEY_FILE?ref=circleci-run" | python3 -c "import sys,json; print(json.load(sys.stdin).get('sha',''))" 2>/dev/null)
  if [ -n "$_ksha" ]; then curl -s -X DELETE -H "Authorization: token ${GH_TOKEN}" -d "{"message":"Remove one-time key [skip ci]","sha":"$_ksha","branch":"circleci-run"}" "https://api.github.com/repos/${GH_USER}/${REPO_NAME}/contents/SECRETS_KEY_FILE" >/dev/null 2>&1; fi
  unset SECRETS_KEY
fi
MODE="logo"
QUALITY="1080p"
LATENCY_MODE="low"
# v16.13-ffmpeg-filters: لوجوهات القنوات الـ12 واللوجو المحفوظ (🖼️)
# بخط اللوجو الأصلي حرفياً من ملف v15.1 الشغال (تحميل وقصّ
# ومقاس ومكان)، والرابط المخصص الجديد بس بضبط تغطية beIN.
if [ "$LOGO_CUSTOM" = "1" ] && [ "$LOGO_SAVED" != "1" ]; then
  # v15.13: تكبير ارتفاع اللوجو المخصص لفوق سنة بسيطة مع تثبيت العرض والقاع؛ المحفوظ زي ما هو
  LOGO_POS_2160="overlay=W-w-180:150"; LOGO_POS_1080="overlay=W-w-90:75"; LOGO_POS_720="overlay=W-w-60:49"
  LOGO_SCALE_2160="scale=w='if(gt(iw/ih,3),450,round(iw*68/ih))':h='if(gt(iw/ih,3),68,68)'"
  LOGO_SCALE_1080="scale=w='if(gt(iw/ih,3),225,round(iw*34/ih))':h='if(gt(iw/ih,3),34,34)'"
  LOGO_SCALE_720="scale=w='if(gt(iw/ih,3),150,round(iw*23/ih))':h='if(gt(iw/ih,3),23,23)'"
else
  # v16.13-ffmpeg-filters: لوجوهات القنوات واللوجو المحفوظ حرفياً زي ملف
  # المستخدم الشغال (v15.1): ارتفاع ثابت ومكان أصلي، من غير صندوق.
  LOGO_POS_2160="overlay=W-w-100:48"; LOGO_POS_1080="overlay=W-w-50:24"; LOGO_POS_720="overlay=W-w-35:20"
  LOGO_SCALE_2160="scale=-1:170"
  LOGO_SCALE_1080="scale=-1:85"
  LOGO_SCALE_720="scale=-1:55"
fi
STREAM_START_EPOCH=$(date +%s)
FIRST_FRAME_EPOCH=""
if [ "$LATENCY_MODE" = "low" ]; then
  LAT_TXT="⚡ تأخير منخفض"; PROBE_SZ=1000000; ANALYZE_US=1000000; MV_PROBE_SZ=1000000; RTMP_BUF=1000; MV_GOP=30
else
  LAT_TXT="🎯 متوازن"; PROBE_SZ=10000000; ANALYZE_US=10000000; MV_PROBE_SZ=3000000; RTMP_BUF=3000; MV_GOP=60
fi
SEAMLESS="1"
AUTO_DOWN="1"
MV_LAYOUT="side"
MV_AUDIO="0"
MV_AUTO="0"
MV_FRAME="0"
IS_PREEMP="0"
FF_PID=""
PROXY_CURL=()
PROXY_FF=()
if [ -n "$PROXY_URL" ]; then
  PROXY_CURL=(--proxy "$PROXY_URL")
  PROXY_FF=(-http_proxy "$PROXY_URL")
  echo "proxy: enabled" >&2
fi

send_tg() {
  if [ -f /tmp/stop ]; then return 0; fi
  curl -s -X POST "https://api.telegram.org/bot${BOT_TOKEN}/sendMessage" -d chat_id=${CHAT_ID} -d parse_mode="HTML" -d text="$1" >/dev/null 2>&1;
}

err_tail() {
  tr '' '
' < "$1" 2>/dev/null | grep -vE 'Parsed_|Stream #' | grep -iE 'error|failed|refused|reset|broken|invalid|denied|timed out|unauthorized|forbidden|not found|403|401|404' | tail -n 6 | sed -E 's#rtmps?://[^ ]*#rtmp://***#g; s#https?://[^ ]*#http://***#g; s#[<>&]##g' | tr '
' ' ' | cut -c1-500
}

trap 'touch /tmp/stop; if [ -n "$FF_PID" ]; then kill -9 "$FF_PID" 2>/dev/null; fi; sudo pkill -9 -f ffmpeg 2>/dev/null; exit 0' SIGINT SIGTERM EXIT

(
  while true; do
sleep 3
STOP_CHK=$(curl -s -o /dev/null -w "%{http_code}" -H "Authorization: token ${GH_TOKEN}" "https://api.github.com/repos/${GH_USER}/${REPO_NAME}/contents/STOP")
if [ "$STOP_CHK" = "200" ]; then
  touch /tmp/stop
  sudo pkill -9 -f ffmpeg 2>/dev/null
  kill -9 $MAIN_PID 2>/dev/null
  exit 0
fi
  done
) &

if ! command -v ffmpeg &> /dev/null; then
  sudo apt-get update -qq && sudo apt-get install -yqq ffmpeg >/dev/null 2>&1
fi

# v16.11: توافق نسخ ffmpeg (CircleCI أقدم من GitHub): اكتشاف الخيارات
# المدعومة فعلياً بدل افتراضها، عشان خيار جديد ما يوقعش البث كله.
FF_HTTP_HELP=$(ffmpeg -hide_banner -h protocol=http 2>/dev/null || true)
RECONNECT_EXTRA=()
for _ro in reconnect_at_eof reconnect_streamed reconnect_on_network_error; do
  if printf '%s' "$FF_HTTP_HELP" | grep -qw "$_ro"; then RECONNECT_EXTRA+=("-$_ro" 1); fi
done
if printf '%s' "$FF_HTTP_HELP" | grep -qw reconnect_on_http_error; then
  RECONNECT_EXTRA+=(-reconnect_on_http_error 4xx,5xx)
fi
if ffmpeg -hide_banner -h full 2>/dev/null | grep -qw fps_mode; then
  FPS_MODE_OPTS=(-fps_mode cfr)
else
  FPS_MODE_OPTS=(-vsync cfr)
fi
echo "ffmpeg: $(ffmpeg -version 2>/dev/null | head -n 1) | reconnect_extra: ${RECONNECT_EXTRA[*]:-none} | fps: ${FPS_MODE_OPTS[*]}" >&2
# v16.13: فحص مكونات ffmpeg فعلياً (libx264/فلاتر الكشف/tee)؛ نسخة CircleCI
# القديمة ممكن ينقصها مكوّن فيقع الخرج بـ Conversion failed من غير سبب واضح.
# لو ناقص حاجة أساسية ننزّل نسخة ثابتة كاملة مرة واحدة على المكينة.
ff_has_encoder() { ffmpeg -hide_banner -encoders 2>/dev/null | grep -qw "$1"; }
ff_has_filter() { ffmpeg -hide_banner -filters 2>/dev/null | grep -qw "$1"; }
ff_has_muxer() { ffmpeg -hide_banner -muxers 2>/dev/null | grep -qw "$1"; }
FF_MISSING=""
ff_has_encoder libx264 || FF_MISSING="$FF_MISSING libx264"
ff_has_muxer tee || FF_MISSING="$FF_MISSING tee"
ff_has_muxer segment || FF_MISSING="$FF_MISSING segment"
if [ -n "$FF_MISSING" ]; then
  echo "ffmpeg missing:$FF_MISSING - trying static build" >&2
  if curl -sL --max-time 120 -o /tmp/ffmpeg-static.tar.xz https://johnvansickle.com/ffmpeg/releases/ffmpeg-release-amd64-static.tar.xz && mkdir -p /tmp/ffstatic && tar -xJf /tmp/ffmpeg-static.tar.xz -C /tmp/ffstatic --strip-components=1 2>/dev/null && [ -x /tmp/ffstatic/ffmpeg ]; then
    export PATH="/tmp/ffstatic:$PATH"
    echo "ffmpeg static: $(ffmpeg -version 2>/dev/null | head -n 1)" >&2
  fi
fi
FF_HAS_BLACKDETECT=0; ff_has_filter blackdetect && FF_HAS_BLACKDETECT=1
FF_HAS_FREEZEDETECT=0; ff_has_filter freezedetect && FF_HAS_FREEZEDETECT=1
FF_HAS_SILENCEDETECT=0; ff_has_filter silencedetect && FF_HAS_SILENCEDETECT=1
echo "ffmpeg components: x264=$(ff_has_encoder libx264 && echo yes || echo NO) black=$FF_HAS_BLACKDETECT freeze=$FF_HAS_FREEZEDETECT silence=$FF_HAS_SILENCEDETECT tee=$(ff_has_muxer tee && echo yes || echo NO)" >&2

if [ "$IS_PREEMP" = "1" ]; then
  send_tg "⚡ <b>استعداد النقل:</b> المكينة البديلة (${REPO_NAME}) جاهزة لقناة <b>${CHANNEL_NAME}</b> وتنتظر إغلاق القديمة للتدخل فوراً..."
  sleep 15
else
  if [ -n "$MAC_ADDRESS" ]; then MAC_STATUS="موجود ✅"; else MAC_STATUS="غير موجود ❌"; fi
  send_tg "⚙️ المكينة (<code>${REPO_NAME}</code>) تبدأ الآن لقناة: <b>${CHANNEL_NAME}</b> 📡%0Aالجودة: <b>${QUALITY}</b>%0A🔑 الماك: <b>${MAC_STATUS}</b> | الإصدار: <b>v16.13-ffmpeg-filters</b>%0A⚡ وضع التأخير: <b>${LAT_TXT}</b>"
fi

if [ "$MODE" = "logo" ]; then
if [ "$LOGO_CUSTOM" = "1" ] && [ "$LOGO_SAVED" != "1" ]; then
  # v16.2: تحميل اللوجو بـ User-Agent متصفح وإعادة محاولة، وتنبيه صريح لو فشل
  # (قبل كده كان بيتبدل بصورة شفافة بصمت فالبث يطلع من غير لوجو من غير ما تعرف)
  LOGO_HTTP="000"
  for _ua in "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36" "VLC/3.0.20 LibVLC/3.0.20"; do
    LOGO_HTTP=$(curl -sL -k --retry 2 --connect-timeout 10 --max-time 30 -A "$_ua" -H "Accept: image/png,image/jpeg,image/webp,image/gif,*/*" -o raw_logo.png -w "%{http_code}" "$LOGO_URL" 2>/dev/null)
    if [ "$LOGO_HTTP" = "200" ] && [ -s raw_logo.png ] && file raw_logo.png 2>/dev/null | grep -qE 'image|bitmap'; then break; fi
  done
  if [ ! -s raw_logo.png ] || ! file raw_logo.png 2>/dev/null | grep -qE 'image|bitmap'; then
    send_tg "⚠️ <b>تنبيه اللوجو:</b> تعذر تحميل صورة اللوجو على المكينة (HTTP ${LOGO_HTTP})، فالبث هيكمل من غير لوجو. غالباً موقع رفع الصورة حاظر سيرفرات GitHub أو الرابط انتهى. احفظ اللوجو تاني برابط مباشر من موقع تاني وجرّب."
  fi
  # v16.13-ffmpeg-filters: استعادة مسافات كود قص اللوجو اللي اتكسرت في إعادة هيكلة v16 (كان بيقع بـ IndentationError فيفضل اللوجو بهوامشه الشفافة ويتصغر لحد ما يختفي)
  # قصّ الهوامش الشفافة حوالين اللوجو قبل التركيب.
  # v15.4: الحجم بارتفاع 40 عند 1080p ومكان 64 من فوق، زي مظهر اللوجو المحفوظ،
  # عشان اللوجو العريض من رابط مخصص يطلع بنفس مقاس اللوجو المحفوظ بالظبط.
  # الطريقة القديمة كانت بتفك PNG يدوياً وبتفترض RGBA من غير فلاتر صفوف،
  # فكانت بتفشل مع أغلب اللوجوهات المخصصة (palette/RGB/فلاتر) ويفضل
  # اللوجو بهوامشه فيظهر بعيد عن الركن وصغير. دلوقتي ffmpeg نفسه يفك
  # الصورة لـ RGBA (أي صيغة: PNG/JPEG/WebP/GIF أول فريم) ونحسب حدود
  # البكسلات غير الشفافة بـ Python stdlib بس، وبعدين نقص الأصل.
  python3 -c "
import subprocess
try:
    probe = subprocess.run(['ffprobe','-v','error','-select_streams','v:0','-show_entries','stream=width,height','-of','csv=p=0','raw_logo.png'], capture_output=True, text=True, timeout=20)
    w, h = [int(x) for x in probe.stdout.strip().split(',')[:2]]
    dw = min(w, 1000)
    dh = max(1, round(h * dw / w))
    dec = subprocess.run(['ffmpeg','-v','error','-i','raw_logo.png','-frames:v','1','-vf','scale=%d:%d,format=rgba' % (dw, dh),'-f','rawvideo','-'], capture_output=True, timeout=30)
    raw = dec.stdout
    stride = dw * 4
    min_x, max_x, min_y, max_y = dw, -1, dh, -1
    for y in range(dh):
        row = raw[y*stride:(y+1)*stride]
        if len(row) < stride: break
        alphas = row[3::4]
        xs = [x for x, a in enumerate(alphas) if a > 15]
        if xs:
            if xs[0] < min_x: min_x = xs[0]
            if xs[-1] > max_x: max_x = xs[-1]
            if y < min_y: min_y = y
            if y > max_y: max_y = y
    if max_x >= 0 and (max_x - min_x + 1 < dw * 0.99 or max_y - min_y + 1 < dh * 0.99):
        sx = w / dw; sy = h / dh
        cx = max(0, int(min_x * sx)); cy = max(0, int(min_y * sy))
        cw = min(w - cx, max(1, round((max_x - min_x + 1) * sx)))
        ch = min(h - cy, max(1, round((max_y - min_y + 1) * sy)))
        r = subprocess.run(['ffmpeg','-v','error','-i','raw_logo.png','-frames:v','1','-vf','crop=%d:%d:%d:%d,format=rgba' % (cw, ch, cx, cy),'logo.png','-y'], timeout=30)
        if r.returncode != 0:
            subprocess.run(['cp','raw_logo.png','logo.png'])
        else:
            print('logo-trim: %dx%d -> crop %dx%d+%d+%d' % (w, h, cw, ch, cx, cy))
    else:
        subprocess.run(['cp','raw_logo.png','logo.png'])
except Exception as e:
    print('logo-trim fallback:', e)
    subprocess.run(['cp','raw_logo.png','logo.png'])
" 2>&1 | head -n 2
  if [ ! -s logo.png ]; then cp raw_logo.png logo.png 2>/dev/null; fi
  if ! file logo.png 2>/dev/null | grep -qE 'image|bitmap'; then
echo "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAACklEQVR4nGMAAQAABQABDQottAAAAABJRU5ErkJggg==" | base64 -d > logo.png
  fi
else
  # v16.13-ffmpeg-filters: تحميل وقصّ اللوجو المحفوظ/القنوات حرفياً من v15.1
  curl -sL -k -o raw_logo.png "$LOGO_URL" >/dev/null 2>&1
  python3 -c "
import zlib, struct, subprocess
try:
    with open('raw_logo.png', 'rb') as f: data = f.read()
    pos = 8; idat = b''
    while pos < len(data):
        l, = struct.unpack('>I', data[pos:pos+4]); t = data[pos+4:pos+8]
        if t == b'IDAT': idat += data[pos+8:pos+8+l]
        pos += 8 + l + 4
    raw = zlib.decompress(idat)
    width, height = struct.unpack('>II', data[16:24])
    stride = 1 + width * 4
    min_x, max_x, min_y, max_y = width, 0, height, 0
    found = False
    for y in range(height):
        row = raw[y*stride + 1 : (y+1)*stride]
        alphas = row[3::4]
        for x, a in enumerate(alphas):
            if a > 15:
                found = True
                if x < min_x: min_x = x
                if x > max_x: max_x = x
                if y < min_y: min_y = y
                if y > max_y: max_y = y
    if found and (max_x - min_x < width - 10 or max_y - min_y < height - 10):
        cw = max_x - min_x + 1
        ch = max_y - min_y + 1
        subprocess.run(['ffmpeg', '-v', 'error', '-i', 'raw_logo.png', '-vf', f'crop={cw}:{ch}:{min_x}:{min_y}', 'logo.png', '-y'])
    else:
        subprocess.run(['cp', 'raw_logo.png', 'logo.png'])
except Exception:
    subprocess.run(['cp', 'raw_logo.png', 'logo.png'])
" 2>/dev/null
  if [ ! -s logo.png ]; then cp raw_logo.png logo.png 2>/dev/null; fi
  if ! file logo.png 2>/dev/null | grep -qE 'image|bitmap'; then
    echo "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAACklEQVR4nGMAAQAABQABDQottAAAAABJRU5ErkJggg==" | base64 -d > logo.png
  fi
fi
fi

ALL_SRC="$RAW_INPUT $BACKUP1_URL $BACKUP2_URL $MV_URLS"
if [[ "$ALL_SRC" == *"youtube.com"* ]] || [[ "$ALL_SRC" == *"youtu.be"* ]]; then
  sudo apt-get install -yqq python3-pip >/dev/null 2>&1
  pip install --break-system-packages -q yt-dlp >/dev/null 2>&1
fi

# ---- المصادر: أساسي + احتياطي (حتى 2). التبديل عند توقف/تجمّد المصدر، والرجوع للأساسي عند عودته ----
SRC_LIST=("$RAW_INPUT")
[ -n "$BACKUP1_URL" ] && SRC_LIST+=("$BACKUP1_URL")
[ -n "$BACKUP2_URL" ] && SRC_LIST+=("$BACKUP2_URL")
SRC_COUNT=${#SRC_LIST[@]}
SRC_IDX=0
FORCE_IDX=0
LAST_NOTIFY=0
STALL_LIMIT=${STALL_LIMIT:-30}
PROBE_SECS=${PRIMARY_PROBE_SECS:-60}
SLOW_LIMIT=${SLOW_LIMIT:-40}
SLOW_WARMUP=${SLOW_WARMUP:-25}
QUALITY_NOW="$QUALITY"
SLOW_NOTED=0
# v13: كشف السواد/التجميد/الصمت على المكينة بس (فلاتر ffmpeg عابرة، بدون تأخير إضافي).
# blackdetect بيعلن الفترة بعد انتهائها، فالسواد المستمر بيتلقط من freezedetect
# لأن الصورة السوداء ثابتة. Direct Copy: مفيش فلاتر فيديو من غير إعادة ترميز،
# فبيفضل كشف توقف الإطارات + كشف الصمت على الصوت المعاد ترميزه.
BLACK_LIMIT=8
FREEZE_LIMIT=8
SILENCE_LIMIT=15
DETECT_COOLDOWN=120
HEAL_HEALTHY_RESET=180
VID_DETECT=""
[ "${FF_HAS_BLACKDETECT:-1}" = "1" ] && VID_DETECT="blackdetect=d=$BLACK_LIMIT:pix_th=0.10"
if [ "${FF_HAS_FREEZEDETECT:-1}" = "1" ]; then [ -n "$VID_DETECT" ] && VID_DETECT="$VID_DETECT,"; VID_DETECT="${VID_DETECT}freezedetect=n=-60dB:d=$FREEZE_LIMIT"; fi
[ -z "$VID_DETECT" ] && VID_DETECT="null"
AUD_DETECT="anull"
[ "${FF_HAS_SILENCEDETECT:-1}" = "1" ] && AUD_DETECT="silencedetect=noise=-50dB:d=$SILENCE_LIMIT"
DETECT_STATE="normal"
AUDIO_STATE="normal"
DETECT_REASON=""
DETECT_WHY=""
LAST_DETECT_EPOCH=0
LAST_FREEZE_START=""
LAST_SILENCE_START=""
HEAL_STEP=0
HEAL_LAST_REASON=""
HEAL_HEALTHY_SINCE=0

heal_advance() {
  if [ -f /tmp/stop ]; then return 0; fi
  # $1=السبب $2=الإجراء — يقدّم سلم الإصلاح ويبعت خط زمني مختصر (مخنوق 60ث)
  HEAL_STEP=$((HEAL_STEP + 1))
  if [ "$HEAL_STEP" -gt 4 ]; then HEAL_STEP=4; fi
  HEAL_LAST_REASON="$1"
  HEAL_HEALTHY_SINCE=0
  local now_t=$(date +%s)
  if [ "$IS_PREEMP" = "0" ] && [ $((now_t - LAST_NOTIFY)) -ge 60 ]; then
send_tg "🩹 <b>إصلاح ذاتي خطوة $HEAL_STEP/4</b> لقناة <b>${CHANNEL_NAME}</b>%0Aالسبب: $1%0Aالإجراء: $2"
LAST_NOTIFY=$now_t
  fi
}

heal_healthy_tick() {
  # بث سليم متواصل HEAL_HEALTHY_RESET ثانية يصفّر سلم الإصلاح
  local now_t=$(date +%s)
  if [ "$HEAL_HEALTHY_SINCE" = "0" ]; then HEAL_HEALTHY_SINCE=$now_t; fi
  if [ "$HEAL_STEP" -gt 0 ] && [ $((now_t - HEAL_HEALTHY_SINCE)) -ge "$HEAL_HEALTHY_RESET" ]; then
HEAL_STEP=0
HEAL_LAST_REASON=""
  fi
}

detect_scan() {
  # $1=ملف السجل — يحدّث DETECT_STATE/AUDIO_STATE وDETECT_REASON لو حدث مستمر جديد
  DETECT_REASON=""
  local logf="$1"
  [ -s "$logf" ] || return 0
  local tail_txt=$(tail -c 30000 "$logf" 2>/dev/null | tr '' '
')
  local f_start=$(printf '%s' "$tail_txt" | grep -o 'freeze_start:[[:space:]]*[0-9.]*' | tail -n 1 | grep -o '[0-9.]*$')
  local f_end=$(printf '%s' "$tail_txt" | grep -o 'freeze_end:[[:space:]]*[0-9.]*' | tail -n 1 | grep -o '[0-9.]*$')
  local s_start=$(printf '%s' "$tail_txt" | grep -o 'silence_start:[[:space:]]*[0-9.]*' | tail -n 1 | grep -o '[0-9.]*$')
  local s_end=$(printf '%s' "$tail_txt" | grep -o 'silence_end:[[:space:]]*[0-9.]*' | tail -n 1 | grep -o '[0-9.]*$')
  DETECT_STATE="normal"; AUDIO_STATE="normal"
  if [ -n "$f_start" ] && { [ -z "$f_end" ] || awk -v a="$f_start" -v b="$f_end" 'BEGIN{exit !(a > b)}'; }; then
DETECT_STATE="frozen"
if [ "$f_start" != "$LAST_FREEZE_START" ]; then
  LAST_FREEZE_START="$f_start"
  DETECT_REASON="تجميد صورة منذ أكثر من $FREEZE_LIMIT ثواني"
fi
  fi
  if [ -n "$s_start" ] && { [ -z "$s_end" ] || awk -v a="$s_start" -v b="$s_end" 'BEGIN{exit !(a > b)}'; }; then
AUDIO_STATE="silent"
if [ -z "$DETECT_REASON" ] && [ "$s_start" != "$LAST_SILENCE_START" ]; then
  LAST_SILENCE_START="$s_start"
  DETECT_REASON="صمت صوت منذ أكثر من $SILENCE_LIMIT ثانية"
fi
  fi
  # تهدئة: ما نكررش الإصلاح قبل DETECT_COOLDOWN من آخر مرة
  local now_t=$(date +%s)
  if [ -n "$DETECT_REASON" ] && [ $((now_t - LAST_DETECT_EPOCH)) -lt "$DETECT_COOLDOWN" ]; then
DETECT_REASON=""
  fi
  if [ -n "$DETECT_REASON" ]; then LAST_DETECT_EPOCH=$now_t; fi
}

src_label() {
  if [ "$1" = "0" ]; then echo "الأساسي"; else echo "الاحتياطي $1"; fi
}

set_hdr() {
  UA=""
  EXTRA_HDRS=""
  if [[ "$1" == *"cloudflare"* ]] || [[ "$1" == *".gs"* ]] || [[ "$1" == *".is"* ]]; then
UA="Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36"
EXTRA_HDRS="Connection: keep-alive"$'
'"Accept: */*"$'
'
  fi
  # v10.6: مصدر Xtream ياخد UA مشغّل IPTV بدل UA ffmpeg الافتراضي
  # (بعض اللوحات بتحظر ffmpeg وترجع 401)، وهيدرات MAG/الماك تبقى
  # لمصادر live.php بس عشان ما تتلخبطش على مصدر تاني في نفس البث.
  if [[ "$1" =~ /(live|movie|series)/[^/]+/[^/]+/[^/]+\.(ts|m3u8) ]]; then
UA="VLC/3.0.20 LibVLC/3.0.20"
EXTRA_HDRS="Connection: keep-alive"$'
'"Accept: */*"$'
'
  fi
  if [ -n "$MAC_ADDRESS" ] && [[ "$1" == *"live.php"* ]]; then
UA="Mozilla/5.0 (QtEmbedded; U; Linux; C) MAG200 stbapp ver: 2 rev: 250 Safari/533.3"
EXTRA_HDRS="Cookie: mac=$MAC_ADDRESS; stb_lang=en; timezone=Europe/Paris"$'
'"X-User-Agent: Model: MAG250; Link: Ethernet"$'
'"Connection: keep-alive"$'
'
  fi
  # v15-user-isolation: بروفايل فاتح المصدر اللي نجح في الفحص التمهيدي يغلب أي إعداد عام
  if [ -n "${SRC_PROFILE[$2]:-}" ]; then
UA="${SRC_UA[$2]:-}"
EXTRA_HDRS="${SRC_HDRS[$2]:-}"
  fi
}

# ffmpeg لا يتعامل صح مع تحويل 302 في بوابات live.php (بيضيّع الهيدرات ويرجع 502/EOF).
# نحلّ الرابط بـ curl الأول (بيتبع الهيدرات صح) ونعطي ffmpeg الرابط المباشر بالتوكن.
resolve_portal_url() {
  local u="$1"
  if [[ "$u" == *"live.php"* ]] && [ -n "$GH_TOKEN" ] && [ -n "$GH_USER" ] && [ -n "$REPO_NAME" ]; then
local bot_token_url
bot_token_url=$(GH_USER="$GH_USER" REPO_NAME="$REPO_NAME" GH_TOKEN="$GH_TOKEN" python3 - <<'PYEOF'
import os, sys, time, json, base64, random, urllib.request, urllib.error
gh = os.environ.get('GH_TOKEN', '')
user = os.environ.get('GH_USER', '')
repo = os.environ.get('REPO_NAME', '')
req_id = str(int(time.time())) + '-' + str(random.randint(100000, 999999))
def api(method, path, payload=None):
    data = json.dumps(payload).encode() if payload is not None else None
    req = urllib.request.Request('https://api.github.com/repos/' + user + '/' + repo + '/contents/' + path, data=data, method=method)
    req.add_header('Authorization', 'token ' + gh)
    req.add_header('Accept', 'application/vnd.github.v3+json')
    if data:
        req.add_header('Content-Type', 'application/json')
    try:
        with urllib.request.urlopen(req, timeout=15) as r:
            return r.status, json.loads(r.read().decode() or '{}')
    except urllib.error.HTTPError as e:
        try:
            return e.code, json.loads(e.read().decode() or '{}')
        except Exception:
            return e.code, dict()
    except Exception:
        return 0, dict()
def put_file(path, content):
    code, info = api('GET', path)
    payload = dict(message='token request [skip ci]', content=base64.b64encode(content.encode()).decode())
    if code == 200 and info.get('sha'):
        payload['sha'] = info.get('sha')
    return api('PUT', path, payload)
code, info = put_file('TOKEN_REQUEST', req_id)
print('bot-resolver: request sent code=' + str(code), file=sys.stderr)
deadline = time.time() + 100
while time.time() < deadline:
    time.sleep(3)
    code, info = api('GET', 'TOKEN_URL')
    if code != 200:
        continue
    try:
        txt = base64.b64decode(info.get('content', '')).decode()
    except Exception:
        continue
    lines = txt.strip().splitlines()
    if len(lines) >= 2 and lines[0].strip() == req_id and lines[1].strip().startswith('http'):
        print(lines[1].strip())
        sys.exit(0)
print('bot-resolver: timeout waiting for token', file=sys.stderr)
sys.exit(1)
PYEOF
)
if [ -n "$bot_token_url" ] && [ "$bot_token_url" != "$u" ]; then
  echo "resolve_portal: via bot resolver ok" >&2
  echo "$bot_token_url"
  return 0
fi
echo "resolve_portal: bot resolver failed/timeout, falling back" >&2
  fi
  if [ -n "$RESOLVER_URL" ] && [[ "$u" == *"live.php"* ]]; then
local enc rjson rurl
enc=$(python3 -c "import sys,urllib.parse; print(urllib.parse.quote(sys.argv[1], safe=''))" "$u" 2>/dev/null)
if [ -n "$enc" ]; then
  rjson=$(curl -s "${PROXY_CURL[@]}" --max-time 15 "$RESOLVER_URL?url=$enc" 2>/dev/null)
  rurl=$(echo "$rjson" | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('url') or '')" 2>/dev/null)
  echo "resolve_portal: via resolver rurl=${rurl:0:80}" >&2
  if [ -n "$rurl" ] && [ "$rurl" != "$u" ]; then
    echo "$rurl"
    return 0
  fi
fi
  fi
  if [[ "$u" == *"live.php"* ]] && [ -n "$MAC_ADDRESS" ]; then
local out code loc host portal_host hs hs_code token
portal_host=$(echo "$u" | sed -E 's#^https?://([^/]+).*##')
out=$(curl -s "${PROXY_CURL[@]}" --max-time 15 -A "Mozilla/5.0 (QtEmbedded; U; Linux; C) MAG200 stbapp ver: 2 rev: 250 Safari/533.3" -H "Cookie: mac=$MAC_ADDRESS; stb_lang=en; timezone=Europe/Paris" -H "X-User-Agent: Model: MAG250; Link: Ethernet" -o /dev/null -w "%{http_code} %{redirect_url}" "$u" 2>/dev/null)
code="${out%% *}"; loc="${out#* }"
host=$(echo "$loc" | cut -d/ -f3)
echo "resolve_portal: http=$code resolved_host=${host:-none}" >&2
if [ -n "$loc" ] && [ "$loc" != "$u" ]; then echo "$loc"; return; fi
echo "resolve_portal: first try failed (http=$code), doing Stalker handshake to authenticate this IP/MAC" >&2
hs=$(curl -s "${PROXY_CURL[@]}" --max-time 15 -A "Mozilla/5.0 (QtEmbedded; U; Linux; C) MAG200 stbapp ver: 2 rev: 250 Safari/533.3" -H "Cookie: mac=$MAC_ADDRESS; stb_lang=en; timezone=Europe/Paris" -H "X-User-Agent: Model: MAG250; Link: Ethernet" -w "
%{http_code}" "http://$portal_host/server/load.php?type=stb&action=handshake&token=&JsHttpRequest=1-xml&mac=$MAC_ADDRESS" 2>/dev/null)
hs_code=$(echo "$hs" | tail -n 1)
token=$(echo "$hs" | grep -o '"token":"[^"]*"' | head -n 1 | cut -d'"' -f4)
echo "resolve_portal: handshake http=$hs_code token_len=${#token}" >&2
if [ -n "$token" ]; then
  curl -s "${PROXY_CURL[@]}" --max-time 15 -A "Mozilla/5.0 (QtEmbedded; U; Linux; C) MAG200 stbapp ver: 2 rev: 250 Safari/533.3" -H "Cookie: mac=$MAC_ADDRESS; stb_lang=en; timezone=Europe/Paris" -H "X-User-Agent: Model: MAG250; Link: Ethernet" -o /dev/null -w "get_profile http=%{http_code}
" "http://$portal_host/server/load.php?type=stb&action=get_profile&token=$token&JsHttpRequest=1-xml&mac=$MAC_ADDRESS" >&2
fi
out=$(curl -s "${PROXY_CURL[@]}" --max-time 15 -A "Mozilla/5.0 (QtEmbedded; U; Linux; C) MAG200 stbapp ver: 2 rev: 250 Safari/533.3" -H "Cookie: mac=$MAC_ADDRESS; stb_lang=en; timezone=Europe/Paris" -H "X-User-Agent: Model: MAG250; Link: Ethernet" -o /dev/null -w "%{http_code} %{redirect_url}" "$u" 2>/dev/null)
code="${out%% *}"; loc="${out#* }"
host=$(echo "$loc" | cut -d/ -f3)
echo "resolve_portal: retry http=$code resolved_host=${host:-none}" >&2
if [ -n "$loc" ] && [ "$loc" != "$u" ]; then echo "$loc"; return; fi
echo "resolve_portal: FAILED after handshake, keeping original URL" >&2
  elif [[ "$u" == *"live.php"* ]]; then
echo "resolve_portal: SKIPPED, MAC_ADDRESS is empty" >&2
  fi
  echo "$u"
}

probe_primary() {
  set_hdr "$RAW_INPUT" 0
  P_URL="$RAW_INPUT"
  if [[ "$RAW_INPUT" == *"youtube.com"* ]] || [[ "$RAW_INPUT" == *"youtu.be"* ]]; then
P_URL=$(yt-dlp -g --no-warnings "$RAW_INPUT" | head -n 1)
[ -z "$P_URL" ] && return 1
  fi
  P_URL=$(resolve_portal_url "$P_URL")
  P_OPTS=(-hide_banner -loglevel error -rw_timeout 8000000 "${PROXY_FF[@]}")
  if [ -n "$UA" ]; then P_OPTS+=(-user_agent "$UA"); fi
  if [ -n "$EXTRA_HDRS" ]; then P_OPTS+=(-headers "$EXTRA_HDRS"); fi
  timeout 25 ffmpeg "${P_OPTS[@]}" -i "$P_URL" -t 3 -f null - >/dev/null 2>&1
}

# v15-user-isolation فاتح مصادر Xtream: فحص تمهيدي على المكينة قبل بدء البث (عادي/Relay).
# الشاشة المتعددة مستبعدة (بلاطات متعددة واتصالات كتير)، وفحص المصدر/أذكى
# مصدر بيختبروا المباشر قصداً، وlive.php/YouTube ما بيتلمسوش. السقف الكلي
# 55 ثانية لكل المصادر، والمحاولات متسلسلة وبتتقفل، ومفيش روابط في اللوج.
SRC_UA=(); SRC_HDRS=(); SRC_PROFILE=()
if [ "$MODE" != "test" ] && [ "$MODE" != "multiview" ] && [ -z "$MV_URLS" ]; then
  echo "CmltcG9ydCBvcywgc3lzLCB0aW1lLCByZSwgYmFzZTY0LCB1cmxsaWIucmVxdWVzdCwgdXJsbGliLmVycm9yLCB1cmxsaWIucGFyc2UKUFJPRklMRVMgPSBbCiAgICAoJ1ZMQycsICdWTEMvMy4wLjIwIExpYlZMQy8zLjAuMjAnLCAiQ29ubmVjdGlvbjoga2VlcC1hbGl2ZVxyXG5BY2NlcHQ6ICovKlxyXG4iKSwKICAgICgnVGl2aU1hdGUnLCAnVGl2aU1hdGUvNC43LjAgKEFuZHJvaWQgMTEpJywgIkNvbm5lY3Rpb246IGtlZXAtYWxpdmVcclxuQWNjZXB0OiAqLypcclxuIiksCiAgICAoJ0tvZGknLCAnS29kaS8yMC4yIChYMTE7IExpbnV4IHg4Nl82NCkgQXBwX0JpdG5lc3MvNjQgVmVyc2lvbi8yMC4yLUdpdDoyMDIzMDYwMS0wZjkwYTYzYzhiJywgIkNvbm5lY3Rpb246IGtlZXAtYWxpdmVcclxuQWNjZXB0OiAqLypcclxuIiksCiAgICAoJ0lQVFZTbWFydGVycycsICdJUFRWU21hcnRlcnNQbGF5ZXInLCAiQ29ubmVjdGlvbjoga2VlcC1hbGl2ZVxyXG5BY2NlcHQ6ICovKlxyXG4iKSwKICAgICgnZmZtcGVnJywgJycsICJDb25uZWN0aW9uOiBrZWVwLWFsaXZlXHJcbkFjY2VwdDogKi8qXHJcbiIpLAogICAgKCdNQUcyMDAnLCAnTW96aWxsYS81LjAgKFF0RW1iZWRkZWQ7IFU7IExpbnV4OyBDKSBNQUcyMDAgc3RiYXBwIHZlcjogMiByZXY6IDI1MCBTYWZhcmkvNTMzLjMnLAogICAgICJYLVVzZXItQWdlbnQ6IE1vZGVsOiBNQUcyNTA7IExpbms6IEV0aGVybmV0XHJcbkNvbm5lY3Rpb246IGtlZXAtYWxpdmVcclxuQWNjZXB0OiAqLypcclxuIiksCiAgICAoJ1ZMQytJY3knLCAnVkxDLzMuMC4yMCBMaWJWTEMvMy4wLjIwJywgIkljeS1NZXRhRGF0YTogMVxyXG5Db25uZWN0aW9uOiBrZWVwLWFsaXZlXHJcbkFjY2VwdDogKi8qXHJcbiIpLApdCmRlZiBub3JtYWxpemUodSk6CiAgICB1ID0gKHUgb3IgJycpLnN0cmlwKCkKICAgIHUgPSByZS5zdWIocideKGh0dHA6Ly9bXi86XSspOjgwKD89L3wkKScsIHInXDEnLCB1LCBmbGFncz1yZS5JKQogICAgdSA9IHJlLnN1YihyJ14oaHR0cHM6Ly9bXi86XSspOjQ0Myg/PS98JCknLCByJ1wxJywgdSwgZmxhZ3M9cmUuSSkKICAgIHJldHVybiB1CmRlZiB2YXJpYW50cyh1cmwpOgogICAgdSA9IG5vcm1hbGl6ZSh1cmwpOyBvdXQgPSBbXQogICAgZGVmIGFkZChsYWJlbCwgY2FuZCk6CiAgICAgICAgaWYgY2FuZCBhbmQgYWxsKGNhbmQgIT0gYyBmb3IgXywgYyBpbiBvdXQpOiBvdXQuYXBwZW5kKChsYWJlbCwgY2FuZCkpCiAgICBhZGQoJ29yaWcnLCB1KQogICAgYWRkKCdleHQnLCByZS5zdWIocidcLih0c3xtM3U4KShcP3wkKScsIGxhbWJkYSBtOiAnLicgKyAoJ20zdTgnIGlmIG0uZ3JvdXAoMSkubG93ZXIoKSA9PSAndHMnIGVsc2UgJ3RzJykgKyBtLmdyb3VwKDIpLCB1LCBmbGFncz1yZS5JKSkKICAgIG0gPSByZS5tYXRjaChyJ14oaHR0cHM/KTovLyhbXi86XSspKDpcZCspPygvLiopPyQnLCB1LCByZS5JKQogICAgaWYgbSBhbmQgbm90IG0uZ3JvdXAoMyk6CiAgICAgICAgc2NoZW1lID0gJ2h0dHBzJyBpZiBtLmdyb3VwKDEpLmxvd2VyKCkgPT0gJ2h0dHAnIGVsc2UgJ2h0dHAnCiAgICAgICAgc3dhcHBlZCA9IHNjaGVtZSArICc6Ly8nICsgbS5ncm91cCgyKSArIChtLmdyb3VwKDQpIG9yICcnKQogICAgICAgIGFkZCgnc2NoZW1lJywgc3dhcHBlZCkKICAgICAgICBhZGQoJ3NjaGVtZStleHQnLCByZS5zdWIocidcLih0c3xtM3U4KShcP3wkKScsIGxhbWJkYSBtbTogJy4nICsgKCdtM3U4JyBpZiBtbS5ncm91cCgxKS5sb3dlcigpID09ICd0cycgZWxzZSAndHMnKSArIG1tLmdyb3VwKDIpLCBzd2FwcGVkLCBmbGFncz1yZS5JKSkKICAgIHJldHVybiBkaWN0KG91dCkKZGVmIGNhbmRpZGF0ZXModXJsLCBwcmVmZXI9JycpOgogICAgdnMgPSB2YXJpYW50cyh1cmwpCiAgICBwcm9mID0ge246ICh1YSwgaCkgZm9yIG4sIHVhLCBoIGluIFBST0ZJTEVTfQogICAgcGxhbiA9IFsoJ29yaWcnLCdWTEMnKSwoJ2V4dCcsJ1ZMQycpLCgnb3JpZycsJ1RpdmlNYXRlJyksKCdvcmlnJywnS29kaScpLAogICAgICAgICAgICAoJ29yaWcnLCdJUFRWU21hcnRlcnMnKSwoJ29yaWcnLCdmZm1wZWcnKSwoJ29yaWcnLCdNQUcyMDAnKSwKICAgICAgICAgICAgKCdleHQnLCdUaXZpTWF0ZScpLCgnc2NoZW1lJywnVkxDJyksKCdzY2hlbWUrZXh0JywnVkxDJyksCiAgICAgICAgICAgICgnb3JpZycsJ1ZMQytJY3knKSwoJ2V4dCcsJ0tvZGknKV0KICAgIGlmIHByZWZlciBpbiBwcm9mIGFuZCBwcmVmZXIgIT0gJ1ZMQyc6CiAgICAgICAgcGxhbiA9IFsoJ29yaWcnLCBwcmVmZXIpXSArIFt4IGZvciB4IGluIHBsYW4gaWYgeCAhPSAoJ29yaWcnLCBwcmVmZXIpXQogICAgbGFiZWxzID0geydvcmlnJzogJycsICdleHQnOiAnICsg2KrYqNiv2YrZhCDYp9mE2KfZhdiq2K/Yp9ivJywgJ3NjaGVtZSc6ICcgKyDYqtio2K/ZitmEINin2YTYqNix2YjYqtmI2YPZiNmEJywgJ3NjaGVtZStleHQnOiAnICsg2KjYsdmI2KrZiNmD2YjZhCDZiNin2YXYqtiv2KfYryd9CiAgICBvdXQsIHNlZW4gPSBbXSwgc2V0KCkKICAgIGZvciB2bCwgcG4gaW4gcGxhbjoKICAgICAgICBjdSA9IHZzLmdldCh2bCkKICAgICAgICBpZiBub3QgY3Ugb3IgKGN1LCBwbikgaW4gc2VlbjogY29udGludWUKICAgICAgICBzZWVuLmFkZCgoY3UsIHBuKSkKICAgICAgICB1YSwgaGRycyA9IHByb2ZbcG5dCiAgICAgICAgb3V0LmFwcGVuZCgocG4gKyBsYWJlbHMuZ2V0KHZsLCAnJyksIGN1LCBwbiwgdWEsIGhkcnMpKQogICAgICAgIGlmIGxlbihvdXQpID49IDEyOiBicmVhawogICAgcmV0dXJuIG91dApkZWYgdHNfc3luY19vayhoZWFkLCB0YWlsLCB0YWlsX3N0YXJ0KToKICAgIGlmIGxlbihoZWFkKSA8IDE4OCAqIDQ6IHJldHVybiBGYWxzZQogICAgZm9yIHMgaW4gcmFuZ2UobWluKDE4OCwgbGVuKGhlYWQpIC0gMTg4ICogMykpOgogICAgICAgIGlmIGFsbChoZWFkW3MgKyBrICogMTg4XSA9PSAweDQ3IGZvciBrIGluIHJhbmdlKDQpKToKICAgICAgICAgICAgaWYgdGFpbDoKICAgICAgICAgICAgICAgIGlkeCA9IChzIC0gdGFpbF9zdGFydCkgJSAxODgKICAgICAgICAgICAgICAgIGNoZWNrcyA9IDAKICAgICAgICAgICAgICAgIHdoaWxlIGlkeCA8IGxlbih0YWlsKSBhbmQgY2hlY2tzIDwgNjoKICAgICAgICAgICAgICAgICAgICBpZiB0YWlsW2lkeF0gIT0gMHg0NzogcmV0dXJuIEZhbHNlCiAgICAgICAgICAgICAgICAgICAgaWR4ICs9IDE4ODsgY2hlY2tzICs9IDEKICAgICAgICAgICAgICAgIGlmIGNoZWNrcyA8IDM6IHJldHVybiBGYWxzZQogICAgICAgICAgICByZXR1cm4gVHJ1ZQogICAgcmV0dXJuIEZhbHNlCmRlZiBzdXN0YWluZWQoY2h1bmtzLCBjYW5kX2RlYWRsaW5lLCB0YXJnZXQsIG1pbl9zcGFuLCBzbG93X2J5dGVzLCBzbG93X3NwYW4sIGVvZl9taW4pOgogICAgdG90YWwgPSAwOyBoZWFkID0gYicnOyB0YWlsID0gYicnOyB0YWlsX3N0YXJ0ID0gMDsgZmlyc3QgPSBOb25lOyBsYXRlID0gRmFsc2UKICAgIHRyeToKICAgICAgICBmb3IgY2h1bmsgaW4gY2h1bmtzOgogICAgICAgICAgICBpZiBub3QgY2h1bms6IGNvbnRpbnVlCiAgICAgICAgICAgIG5vdyA9IHRpbWUudGltZSgpCiAgICAgICAgICAgIGlmIGZpcnN0IGlzIE5vbmU6IGZpcnN0ID0gbm93CiAgICAgICAgICAgIGVsaWYgbm93IC0gZmlyc3QgPj0gMS4wOiBsYXRlID0gVHJ1ZQogICAgICAgICAgICB0b3RhbCArPSBsZW4oY2h1bmspCiAgICAgICAgICAgIGlmIGxlbihoZWFkKSA8IDgxOTI6IGhlYWQgPSAoaGVhZCArIGNodW5rKVs6ODE5Ml0KICAgICAgICAgICAgdGFpbCA9ICh0YWlsICsgY2h1bmspWy04MTkyOl07IHRhaWxfc3RhcnQgPSB0b3RhbCAtIGxlbih0YWlsKQogICAgICAgICAgICBzcGFuID0gbm93IC0gZmlyc3QKICAgICAgICAgICAgaWYgdG90YWwgPj0gMyAqIDEwMjQgKiAxMDI0OiByZXR1cm4gdHNfc3luY19vayhoZWFkLCB0YWlsLCB0YWlsX3N0YXJ0KQogICAgICAgICAgICBpZiB0b3RhbCA+PSB0YXJnZXQgYW5kIHNwYW4gPj0gbWluX3NwYW4gYW5kIChsYXRlIG9yIG1pbl9zcGFuIDw9IDApOgogICAgICAgICAgICAgICAgcmV0dXJuIHRzX3N5bmNfb2soaGVhZCwgdGFpbCwgdGFpbF9zdGFydCkKICAgICAgICAgICAgaWYgc2xvd19ieXRlcyBhbmQgdG90YWwgPj0gc2xvd19ieXRlcyBhbmQgc3BhbiA+PSBzbG93X3NwYW4gYW5kIGxhdGU6CiAgICAgICAgICAgICAgICByZXR1cm4gdHNfc3luY19vayhoZWFkLCB0YWlsLCB0YWlsX3N0YXJ0KQogICAgICAgICAgICBpZiBub3cgPj0gY2FuZF9kZWFkbGluZTogcmV0dXJuIEZhbHNlCiAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHJldHVybiBGYWxzZQogICAgaWYgZW9mX21pbiBhbmQgdG90YWwgPj0gZW9mX21pbjogcmV0dXJuIHRzX3N5bmNfb2soaGVhZCwgdGFpbCwgdGFpbF9zdGFydCkKICAgIHJldHVybiBGYWxzZQpkZWYgcGxheWxpc3RfdXJpKGRhdGEpOgogICAgbGluZXMgPSBbbG4uc3RyaXAoKSBmb3IgbG4gaW4gZGF0YS5kZWNvZGUoJ3V0Zi04JywgJ2lnbm9yZScpLnNwbGl0bGluZXMoKV0KICAgIGZvciBpLCBsbiBpbiBlbnVtZXJhdGUobGluZXMpOgogICAgICAgIGlmIGxuLnN0YXJ0c3dpdGgoJyNFWFQtWC1TVFJFQU0tSU5GJyk6CiAgICAgICAgICAgIGZvciBueHQgaW4gbGluZXNbaSArIDE6XToKICAgICAgICAgICAgICAgIGlmIG54dCBhbmQgbm90IG54dC5zdGFydHN3aXRoKCcjJyk6IHJldHVybiAoJ3ZhcmlhbnQnLCBueHQpCiAgICAgICAgICAgIHJldHVybiBOb25lCiAgICBmb3IgbG4gaW4gbGluZXM6CiAgICAgICAgaWYgbG4gYW5kIG5vdCBsbi5zdGFydHN3aXRoKCcjJyk6IHJldHVybiAoJ3NlZ21lbnQnLCBsbikKICAgIHJldHVybiBOb25lCmRlZiBtYWtlX3JlcSh1cmwsIHVhLCBoZHJzKToKICAgIHJlcSA9IHVybGxpYi5yZXF1ZXN0LlJlcXVlc3QodXJsKQogICAgZm9yIGxpbmUgaW4gaGRycy5zcGxpdCgnXHJcbicpOgogICAgICAgIGlmICc6JyBpbiBsaW5lOgogICAgICAgICAgICBrLCB2ID0gbGluZS5zcGxpdCgnOicsIDEpCiAgICAgICAgICAgIHJlcS5hZGRfaGVhZGVyKGsuc3RyaXAoKSwgdi5zdHJpcCgpKQogICAgcmVxLmFkZF9oZWFkZXIoJ1VzZXItQWdlbnQnLCB1YSBvciAnTGF2Zi82MC4xNi4xMDAnKQogICAgcmV0dXJuIHJlcQpkZWYgdG1vKGNhbmRfZGVhZGxpbmUpOgogICAgcmV0dXJuIG1heCgwLjUsIG1pbigzLjUsIGNhbmRfZGVhZGxpbmUgLSB0aW1lLnRpbWUoKSkpCmRlZiBjaHVua3Nfb2Yocik6CiAgICB3aGlsZSBUcnVlOgogICAgICAgIGQgPSByLnJlYWQoODE5MikKICAgICAgICBpZiBub3QgZDogYnJlYWsKICAgICAgICB5aWVsZCBkCmRlZiBnZXRfcGxheWxpc3Qob3BlbmVyLCB1cmwsIHVhLCBoZHJzLCBjYW5kX2RlYWRsaW5lKToKICAgIGlmIGNhbmRfZGVhZGxpbmUgLSB0aW1lLnRpbWUoKSA8PSAwLjU6IHJldHVybiBOb25lCiAgICB0cnk6CiAgICAgICAgd2l0aCBvcGVuZXIub3BlbihtYWtlX3JlcSh1cmwsIHVhLCBoZHJzKSwgdGltZW91dD10bW8oY2FuZF9kZWFkbGluZSkpIGFzIHI6CiAgICAgICAgICAgIGlmIHIuc3RhdHVzIG5vdCBpbiAoMjAwLCAyMDYpOiByZXR1cm4gTm9uZQogICAgICAgICAgICBkYXRhID0gYicnCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIGZvciBjaHVuayBpbiBjaHVua3Nfb2Yocik6CiAgICAgICAgICAgICAgICAgICAgZGF0YSArPSBjaHVuawogICAgICAgICAgICAgICAgICAgIGlmIGxlbihkYXRhKSA+PSAyNTYgKiAxMDI0IG9yIHRpbWUudGltZSgpID49IGNhbmRfZGVhZGxpbmU6IGJyZWFrCiAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICBwYXNzCiAgICAgICAgICAgIGlmIGInI0VYVE0zVScgbm90IGluIGRhdGFbOjEwMjRdOiByZXR1cm4gTm9uZQogICAgICAgICAgICByZXR1cm4gKGRhdGEsIHIuZ2V0dXJsKCkgb3IgdXJsKQogICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICByZXR1cm4gTm9uZQpkZWYgY2hlY2tfc2VnbWVudChvcGVuZXIsIHVybCwgdWEsIGhkcnMsIGNhbmRfZGVhZGxpbmUpOgogICAgaWYgY2FuZF9kZWFkbGluZSAtIHRpbWUudGltZSgpIDw9IDAuNTogcmV0dXJuIEZhbHNlCiAgICB0cnk6CiAgICAgICAgd2l0aCBvcGVuZXIub3BlbihtYWtlX3JlcSh1cmwsIHVhLCBoZHJzKSwgdGltZW91dD10bW8oY2FuZF9kZWFkbGluZSkpIGFzIHI6CiAgICAgICAgICAgIGlmIHIuc3RhdHVzIG5vdCBpbiAoMjAwLCAyMDYpOiByZXR1cm4gRmFsc2UKICAgICAgICAgICAgcmV0dXJuIHN1c3RhaW5lZChjaHVua3Nfb2YociksIGNhbmRfZGVhZGxpbmUsIDEyOCAqIDEwMjQsIDAsIDAsIDAsIDMyICogMTAyNCkKICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgcmV0dXJuIEZhbHNlCmRlZiBjaGVja19jYW5kaWRhdGUob3BlbmVyLCBjYW5kX3VybCwgdWEsIGhkcnMsIGNhbmRfZGVhZGxpbmUpOgogICAgaWYgY2FuZF9kZWFkbGluZSAtIHRpbWUudGltZSgpIDw9IDAuNTogcmV0dXJuIEZhbHNlCiAgICBkYXRhID0gYicnOyBiYXNlID0gY2FuZF91cmwKICAgIHRyeToKICAgICAgICB3aXRoIG9wZW5lci5vcGVuKG1ha2VfcmVxKGNhbmRfdXJsLCB1YSwgaGRycyksIHRpbWVvdXQ9dG1vKGNhbmRfZGVhZGxpbmUpKSBhcyByOgogICAgICAgICAgICBpZiByLnN0YXR1cyBub3QgaW4gKDIwMCwgMjA2KTogcmV0dXJuIEZhbHNlCiAgICAgICAgICAgIGl0ID0gY2h1bmtzX29mKHIpCiAgICAgICAgICAgIGZpcnN0ID0gYicnCiAgICAgICAgICAgIHRyeToKICAgICAgICAgICAgICAgIGZvciBjaHVuayBpbiBpdDoKICAgICAgICAgICAgICAgICAgICBpZiBjaHVuazogZmlyc3QgPSBjaHVuazsgYnJlYWsKICAgICAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgICAgIHJldHVybiBGYWxzZQogICAgICAgICAgICBpZiBub3QgZmlyc3Q6IHJldHVybiBGYWxzZQogICAgICAgICAgICBpZiBiJyNFWFRNM1UnIG5vdCBpbiBmaXJzdFs6MTAyNF06CiAgICAgICAgICAgICAgICBkZWYgZ2VuKCk6CiAgICAgICAgICAgICAgICAgICAgeWllbGQgZmlyc3QKICAgICAgICAgICAgICAgICAgICBmb3IgYyBpbiBpdDogeWllbGQgYwogICAgICAgICAgICAgICAgcmV0dXJuIHN1c3RhaW5lZChnZW4oKSwgY2FuZF9kZWFkbGluZSwgNTEyICogMTAyNCwgMS44LCAxNjAgKiAxMDI0LCAzLjUsIDApCiAgICAgICAgICAgIGRhdGEgPSBmaXJzdAogICAgICAgICAgICB0cnk6CiAgICAgICAgICAgICAgICBmb3IgY2h1bmsgaW4gaXQ6CiAgICAgICAgICAgICAgICAgICAgZGF0YSArPSBjaHVuawogICAgICAgICAgICAgICAgICAgIGlmIGxlbihkYXRhKSA+PSAyNTYgKiAxMDI0IG9yIHRpbWUudGltZSgpID49IGNhbmRfZGVhZGxpbmU6IGJyZWFrCiAgICAgICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgICAgICBwYXNzCiAgICAgICAgICAgIGJhc2UgPSByLmdldHVybCgpIG9yIGNhbmRfdXJsCiAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHJldHVybiBGYWxzZQogICAgaWYgYicjRVhUTTNVJyBub3QgaW4gZGF0YVs6MTAyNF06IHJldHVybiBGYWxzZQogICAgZm91bmQgPSBwbGF5bGlzdF91cmkoZGF0YSkKICAgIGlmIG5vdCBmb3VuZDogcmV0dXJuIEZhbHNlCiAgICBraW5kLCB1cmkgPSBmb3VuZAogICAgc2VnX3VybCA9IHVybGxpYi5wYXJzZS51cmxqb2luKGJhc2UsIHVyaSkKICAgIGlmIGtpbmQgPT0gJ3ZhcmlhbnQnOgogICAgICAgIHBsID0gZ2V0X3BsYXlsaXN0KG9wZW5lciwgc2VnX3VybCwgdWEsIGhkcnMsIGNhbmRfZGVhZGxpbmUpCiAgICAgICAgaWYgbm90IHBsOiByZXR1cm4gRmFsc2UKICAgICAgICBmb3VuZDIgPSBwbGF5bGlzdF91cmkocGxbMF0pCiAgICAgICAgaWYgbm90IGZvdW5kMiBvciBmb3VuZDJbMF0gIT0gJ3NlZ21lbnQnOiByZXR1cm4gRmFsc2UKICAgICAgICBzZWdfdXJsID0gdXJsbGliLnBhcnNlLnVybGpvaW4ocGxbMV0sIGZvdW5kMlsxXSkKICAgIHJldHVybiBjaGVja19zZWdtZW50KG9wZW5lciwgc2VnX3VybCwgdWEsIGhkcnMsIGNhbmRfZGVhZGxpbmUpCmRlZiBtYWluKCk6CiAgICB1cmwgPSBvcy5lbnZpcm9uLmdldCgnT1BFTkVSX1VSTCcsICcnKQogICAgYnVkZ2V0ID0gZmxvYXQob3MuZW52aXJvbi5nZXQoJ09QRU5FUl9CVURHRVRfU0VDJywgJzUwJykgb3IgNTApCiAgICBwcmVmZXIgPSBvcy5lbnZpcm9uLmdldCgnT1BFTkVSX1BSRUZFUl9QUk9GSUxFJywgJycpCiAgICBwcm94eSA9IG9zLmVudmlyb24uZ2V0KCdQUk9YWV9VUkwnLCAnJykKICAgIG9wZW5lciA9IHVybGxpYi5yZXF1ZXN0LmJ1aWxkX29wZW5lcigKICAgICAgICB1cmxsaWIucmVxdWVzdC5Qcm94eUhhbmRsZXIoeydodHRwJzogcHJveHksICdodHRwcyc6IHByb3h5fSBpZiBwcm94eSBlbHNlIHt9KSkKICAgIGRlYWRsaW5lID0gdGltZS50aW1lKCkgKyBtYXgoNSwgYnVkZ2V0KQogICAgdHJpZWQgPSAwCiAgICBmb3IgbGFiZWwsIGNhbmRfdXJsLCBwbmFtZSwgdWEsIGhkcnMgaW4gY2FuZGlkYXRlcyh1cmwsIHByZWZlcik6CiAgICAgICAgcmVtYWluaW5nID0gZGVhZGxpbmUgLSB0aW1lLnRpbWUoKQogICAgICAgIGlmIHJlbWFpbmluZyA8PSAxOiBicmVhawogICAgICAgIHRyaWVkICs9IDEKICAgICAgICBjYW5kX2RlYWRsaW5lID0gbWluKGRlYWRsaW5lLCB0aW1lLnRpbWUoKSArIDkpCiAgICAgICAgdHJ5OgogICAgICAgICAgICBvayA9IGNoZWNrX2NhbmRpZGF0ZShvcGVuZXIsIGNhbmRfdXJsLCB1YSwgaGRycywgY2FuZF9kZWFkbGluZSkKICAgICAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgICAgICBvayA9IEZhbHNlCiAgICAgICAgaWYgb2s6CiAgICAgICAgICAgIGNoYW5nZWQgPSAwIGlmIChwbmFtZSA9PSAnVkxDJyBhbmQgY2FuZF91cmwgPT0gbm9ybWFsaXplKHVybCkpIGVsc2UgMQogICAgICAgICAgICBwcmludCgnT1BFTkVSX1NUQVRVUz1vaycpCiAgICAgICAgICAgIHByaW50KCdPUEVORVJfVFJJRUQ9JyArIHN0cih0cmllZCkpCiAgICAgICAgICAgIHByaW50KCdPUEVORVJfQ0hBTkdFRD0nICsgc3RyKGNoYW5nZWQpKQogICAgICAgICAgICBwcmludCgnT1BFTkVSX1BST0ZJTEU9JyArIHBuYW1lKQogICAgICAgICAgICBwcmludCgnT1BFTkVSX0xBQkVMX0I2ND0nICsgYmFzZTY0LmI2NGVuY29kZShsYWJlbC5lbmNvZGUoKSkuZGVjb2RlKCkpCiAgICAgICAgICAgIHByaW50KCdPUEVORVJfVVJMX0I2ND0nICsgYmFzZTY0LmI2NGVuY29kZShjYW5kX3VybC5lbmNvZGUoKSkuZGVjb2RlKCkpCiAgICAgICAgICAgIHByaW50KCdPUEVORVJfVUFfQjY0PScgKyBiYXNlNjQuYjY0ZW5jb2RlKHVhLmVuY29kZSgpKS5kZWNvZGUoKSkKICAgICAgICAgICAgcHJpbnQoJ09QRU5FUl9IRFJTX0I2ND0nICsgYmFzZTY0LmI2NGVuY29kZShoZHJzLmVuY29kZSgpKS5kZWNvZGUoKSkKICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgdGltZS5zbGVlcCgwLjMpCiAgICBwcmludCgnT1BFTkVSX1NUQVRVUz1mYWlsJykKICAgIHByaW50KCdPUEVORVJfVFJJRUQ9JyArIHN0cih0cmllZCkpCmlmIF9fbmFtZV9fID09ICdfX21haW5fXyc6CiAgICBtYWluKCkK" | base64 -d > source_opener.py
  OPENER_DEADLINE=$(( $(date +%s) + 55 ))
  OPENER_ANY_OK=0; OPENER_ANY_XTREAM=0; OPENER_PREFER=""
  for ((oi=0; oi<SRC_COUNT; oi++)); do
SRC_UA[$oi]=""; SRC_HDRS[$oi]=""; SRC_PROFILE[$oi]=""
if [[ "${SRC_LIST[$oi]}" =~ /(live|movie|series)/[^/]+/[^/]+/[^/]+\.(ts|m3u8) ]]; then
  OPENER_ANY_XTREAM=1
  OPENER_BUDGET=$(( OPENER_DEADLINE - $(date +%s) ))
  if [ "$OPENER_BUDGET" -ge 5 ]; then
    OPENER_OUT=$(OPENER_URL="${SRC_LIST[$oi]}" OPENER_BUDGET_SEC="$OPENER_BUDGET" OPENER_PREFER_PROFILE="$OPENER_PREFER" PROXY_URL="$PROXY_URL" timeout $((OPENER_BUDGET + 5)) python3 source_opener.py 2>/dev/null)
    OPENER_STATUS=$(printf '%s
' "$OPENER_OUT" | sed -n 's/^OPENER_STATUS=//p' | head -n 1)
    if [ "$OPENER_STATUS" = "ok" ]; then
      OPENER_ANY_OK=1
      OPENER_PROFILE=$(printf '%s
' "$OPENER_OUT" | sed -n 's/^OPENER_PROFILE=//p' | head -n 1)
      OPENER_CHANGED=$(printf '%s
' "$OPENER_OUT" | sed -n 's/^OPENER_CHANGED=//p' | head -n 1)
      OPENER_TRIED=$(printf '%s
' "$OPENER_OUT" | sed -n 's/^OPENER_TRIED=//p' | head -n 1)
      OPENER_LABEL=$(printf '%s
' "$OPENER_OUT" | sed -n 's/^OPENER_LABEL_B64=//p' | head -n 1 | base64 -d 2>/dev/null)
      SRC_LIST[$oi]=$(printf '%s
' "$OPENER_OUT" | sed -n 's/^OPENER_URL_B64=//p' | head -n 1 | base64 -d 2>/dev/null)
      SRC_UA[$oi]=$(printf '%s
' "$OPENER_OUT" | sed -n 's/^OPENER_UA_B64=//p' | head -n 1 | base64 -d 2>/dev/null)
      SRC_HDRS[$oi]=$(printf '%s
' "$OPENER_OUT" | sed -n 's/^OPENER_HDRS_B64=//p' | head -n 1 | base64 -d 2>/dev/null)
      SRC_PROFILE[$oi]="$OPENER_PROFILE"
      OPENER_PREFER="$OPENER_PROFILE"
      if [ "$oi" = "0" ]; then RAW_INPUT="${SRC_LIST[0]}"; fi
      echo "source-opener: source $oi opened with profile $OPENER_PROFILE after $OPENER_TRIED tries" >&2
      sleep 1
      if [ "$OPENER_CHANGED" = "1" ] && [ "$IS_PREEMP" = "0" ]; then
        send_tg "🔓 <b>فاتح المصدر لقناة ${CHANNEL_NAME}:</b> البروفايل اللي اشتغل هو <b>$OPENER_LABEL</b> بعد $OPENER_TRIED محاولة، والبث هيكمل بيه تلقائياً."
      fi
    else
      echo "source-opener: source $oi all profiles failed" >&2
    fi
  fi
fi
  done
  if [ "$OPENER_ANY_XTREAM" = "1" ] && [ "$OPENER_ANY_OK" = "0" ] && [ "$IS_PREEMP" = "0" ]; then
send_tg "❌ <b>فاتح المصدر جرّب كل البروفايلات والبدائل لقناة ${CHANNEL_NAME} ومفيش حاجة فتحت.</b>%0Aغالباً البانل حاظر IP السيرفرات نفسه، ومفيش بروفايل اتصال هيعدي الحظر. الحلول: المزود يفك الحظر، أو مصدر تاني، أو تشغيل من شبكة البيت. هكمل محاولة بالرابط الأصلي على أي حال."
  fi
fi

mapfile -t OUT_URLS < <(printf '%s
' "$OUTPUT_URL" | sed '/^$/d')
OUT_COUNT=${#OUT_URLS[@]}
RELAY_MODE=0
if [ "$SEAMLESS" = "1" ] && { [ "$SRC_COUNT" -gt 1 ] || [ "$OUT_COUNT" -gt 1 ]; }; then RELAY_MODE=1; fi
if [ "$RELAY_MODE" = "0" ] && [ "$OUT_COUNT" -gt 1 ]; then OUTPUT_URL="${OUT_URLS[0]}"; fi

if [ "$MODE" = "test" ]; then
  # ===== اختبار وجهة: يبث شريط اختبار 30 ثانية ويبلّغ بنتيجة الاتصال =====
  case "$QUALITY" in
kick)   T_SIZE="1920x1080"; T_FPS=60; T_VOPTS=(-c:v libx264 -preset veryfast -tune zerolatency -profile:v high -level 4.2 -b:v 8000k -minrate 8000k -maxrate 8000k -bufsize 16000k -x264-params nal-hrd=cbr:force-cfr=1 -pix_fmt yuv420p -g 120 -keyint_min 120 -sc_threshold 0) ;;
kick30) T_SIZE="1920x1080"; T_FPS=30; T_VOPTS=(-c:v libx264 -preset veryfast -tune zerolatency -profile:v high -level 4.2 -b:v 6000k -minrate 6000k -maxrate 6000k -bufsize 12000k -x264-params nal-hrd=cbr:force-cfr=1 -pix_fmt yuv420p -g 60 -keyint_min 60 -sc_threshold 0) ;;
1080p)  T_SIZE="1920x1080"; T_FPS=30; T_VOPTS=(-c:v libx264 -preset veryfast -tune zerolatency -profile:v main -level 4.1 -b:v 3200k -maxrate 3800k -bufsize 7500k -pix_fmt yuv420p -g 60 -keyint_min 60 -sc_threshold 0) ;;
*)      T_SIZE="1280x720";  T_FPS=30; T_VOPTS=(-c:v libx264 -preset veryfast -tune zerolatency -profile:v main -level 3.1 -b:v 2200k -maxrate 2600k -bufsize 5000k -pix_fmt yuv420p -g 60 -keyint_min 60 -sc_threshold 0) ;;
  esac
  send_tg "🧪 <b>اختبار الوجهة بدأ</b>%0A🎯 الجودة: <b>${QUALITY}</b> (${T_SIZE} @ ${T_FPS} إطار)%0Aشريط اختبار متحرك لمدة 30 ثانية..."
  TEST_START=$(date +%s)
  timeout 70 ffmpeg -nostdin -hide_banner -re -f lavfi -i "testsrc2=size=${T_SIZE}:rate=${T_FPS}" -f lavfi -i "sine=frequency=440:sample_rate=44100" -t 30 "${T_VOPTS[@]}" -c:a aac -b:a 128k -ar 44100 -ac 2 -f flv -flvflags no_duration_filesize "${OUT_URLS[0]}" > test.log 2>&1
  TEST_RC=$?
  TEST_T=$(( $(date +%s) - TEST_START ))
  TEST_FR=$(tr '' '
' < test.log | grep -o 'frame= *[0-9]*' | tail -n 1 | tr -dc '0-9')
  TEST_SPD=$(tr '' '
' < test.log | grep -o 'speed= *[0-9.]*x' | tail -n 1 | tr -dc '0-9.')
  echo "--- destination test: rc=$TEST_RC time=${TEST_T}s frames=$TEST_FR ---"
  tail -n 12 test.log | tr '' '
' | sed -E 's#rtmps?://[^ ]*#rtmp://***#g; s#https?://[^ ]*#http://***#g' | tail -n 10
  if [ "$TEST_RC" = "0" ]; then
send_tg "✅ <b>الاتصال نجح</b>: السيرفر استقبل البث ${TEST_T} ثانية (${TEST_FR:-0} إطار، سرعة ${TEST_SPD:-?}x).%0A👀 افتح صفحة المنصة الآن: لو شفت شريط الاختبار المتحرك (ألوان وعدّاد) فالمنصة بتعرض البث، والمشكلة في مصدرك أو إعداداته. ولو مفيش صورة، فالمنصة بتستقبل بس مش بتعرض: راجع مواصفاتها (الدقة والإطارات والبت ريت وفاصل الإطار المفتاحي)."
  else
send_tg "❌ <b>فشل اختبار الوجهة</b> بعد ${TEST_T} ثانية.%0A<code>$(err_tail test.log)</code>"
  fi
  exit 0
fi

# ===== v14 معاينة البث: نسخة مقاطع دوّارة من الخرج المرمّز نفسه على قرص المكينة =====
# tee بيوزع نفس الحزم المرمّزة للوجهة ولمقاطع TS صغيرة (5 ثواني، آخر 12 مقطع
# يعني حوالي دقيقة) من غير سحب المصدر مرة تانية ومن غير أي تأخير على البث.
# فرع المقاطع onfail=ignore: لو فشل، البث الأساسي يكمل زي ما هو.
# ملحوظة: Direct Copy عبر tee محتاج -tag:v 7 وإلا فرع FLV يرفض الترويسة
# (الخرج المباشر كان بيظبط التاج لوحده)، فهو مضاف في فرعي النسخ بس.
mkdir -p preview_segments
PREVIEW_TEE_SEG="[f=segment:segment_time=5:segment_wrap=12:segment_format=mpegts:onfail=ignore]preview_segments/seg%03d.ts"
tee_escape() {
  python3 -c 'import sys; s = sys.argv[1]; b = chr(92); sys.stdout.write(s.replace(b, b + b).replace("|", b + "|").replace("[", b + "[").replace("]", b + "]"))' "$1"
}

# ===== v11 صحة البث: مستجيب على المكينة بس، بيرد عند الطلب عن طريق ملفات المستودع =====
# v13: كشف حقيقي بفلاتر blackdetect/freezedetect/silencedetect على المكينة.
HEALTH_START_EPOCH=$STREAM_START_EPOCH
write_health_state() {
  local startup_sec=""
  if [ -n "$FIRST_FRAME_EPOCH" ]; then startup_sec=$((FIRST_FRAME_EPOCH - STREAM_START_EPOCH)); fi
  printf 'SRC_IDX=%s
QUALITY_NOW=%s
OUT_COUNT=%s
SRC_COUNT=%s
MODE=%s
START_EPOCH=%s
LATENCY_MODE=%s
STARTUP_SEC=%s
PICTURE=%s
AUDIO=%s
HEAL_STEP=%s
HEAL_REASON=%s
' "${SRC_IDX:-0}" "${QUALITY_NOW:-$QUALITY}" "${OUT_COUNT:-1}" "${SRC_COUNT:-1}" "$MODE" "$HEALTH_START_EPOCH" "$LATENCY_MODE" "$startup_sec" "${DETECT_STATE:-normal}" "${AUDIO_STATE:-normal}" "${HEAL_STEP:-0}" "${HEAL_LAST_REASON:-}" > health_state.env 2>/dev/null
}
write_health_state
(
  GH_USER="$GH_USER" REPO_NAME="$REPO_NAME" GH_TOKEN="$GH_TOKEN" BOT_TOKEN="$BOT_TOKEN" CHAT_ID="$CHAT_ID" CHANNEL_NAME="$CHANNEL_NAME" LAT_TXT="$LAT_TXT" python3 - <<'PYEOF'
import os, time, json, base64, re, glob, html, subprocess, urllib.request, urllib.error
gh = os.environ.get('GH_TOKEN', ''); user = os.environ.get('GH_USER', ''); repo = os.environ.get('REPO_NAME', '')
bot_token = os.environ.get('BOT_TOKEN', ''); chat_id = os.environ.get('CHAT_ID', '')
channel_name = os.environ.get('CHANNEL_NAME', 'قناة بث'); lat_txt = os.environ.get('LAT_TXT', '')
def api(method, path, payload=None):
    data = json.dumps(payload).encode() if payload is not None else None
    req = urllib.request.Request('https://api.github.com/repos/' + user + '/' + repo + '/contents/' + path, data=data, method=method)
    req.add_header('Authorization', 'token ' + gh); req.add_header('Accept', 'application/vnd.github.v3+json')
    if data: req.add_header('Content-Type', 'application/json')
    try:
        with urllib.request.urlopen(req, timeout=15) as r: return r.status, json.loads(r.read().decode() or '{}')
    except urllib.error.HTTPError as e:
        try: return e.code, json.loads(e.read().decode() or '{}')
        except Exception: return e.code, dict()
    except Exception: return 0, dict()
def parse_log(path):
    try:
        with open(path, 'rb') as f:
            f.seek(0, 2); size = f.tell(); f.seek(max(0, size - 20000))
            txt = f.read().decode('utf-8', 'replace').replace('\r', '\n')
    except Exception:
        return {}
    out = {}
    for line in reversed(txt.splitlines()):
        if 'frame=' in line and 'fps=' in line:
            for key, pat in [('frame', r'frame=\s*(\d+)'), ('fps', r'fps=\s*([\d.]+)'),
                             ('bitrate', r'bitrate=\s*([\d.]+\s*[kKmM]?bits/s)'),
                             ('speed', r'speed=\s*([\d.]+)x'), ('stream_time', r'time=\s*([\d:.]+)'),
                             ('drop', r'drop=\s*(\d+)')]:
                m = re.search(pat, line)
                if m: out[key] = m.group(1).replace(' ', '')
            break
    for k in ('frame', 'drop'):
        if k in out:
            try: out[k] = int(out[k])
            except Exception: pass
    for k in ('fps', 'speed'):
        if k in out:
            try: out[k] = float(out[k])
            except Exception: pass
    if 'bitrate' not in out:
        # v14.1: tee بيخلي ffmpeg يكتب bitrate=N/A، فنحسبه من آخر مقطع معاينة مكتمل
        try:
            segs = sorted((os.path.getmtime(s), s) for s in glob.glob('preview_segments/seg*.ts') if os.path.getsize(s) > 10240)
            if len(segs) >= 2:
                seg = segs[-2][1]
                r = subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'format=bit_rate', '-of', 'csv=p=0', seg], capture_output=True, text=True, timeout=10)
                br = int(float((r.stdout or '').strip()))
                if br > 0: out['bitrate'] = str(round(br / 1000)) + 'kbits/s'
        except Exception:
            pass
    return out
def read_state():
    st = {}
    try:
        for line in open('health_state.env', encoding='utf-8'):
            if '=' in line:
                k, v = line.strip().split('=', 1); st[k] = v
    except Exception: pass
    return st
def tg_send_text(text):
    try:
        subprocess.run(['curl', '-s', '-X', 'POST',
                        'https://api.telegram.org/bot' + bot_token + '/sendMessage',
                        '-d', 'chat_id=' + str(chat_id), '-d', 'parse_mode=HTML',
                        '-d', 'text=' + text], capture_output=True, timeout=30)
    except Exception:
        pass

def tg_send_file(kind, path, caption):
    method = 'sendVideo' if kind == 'clip' else 'sendPhoto'
    field = 'video' if kind == 'clip' else 'photo'
    cmd = ['curl', '-s', '-X', 'POST',
           'https://api.telegram.org/bot' + bot_token + '/' + method,
           '-F', 'chat_id=' + str(chat_id), '-F', 'parse_mode=HTML',
           '-F', 'caption=' + caption, '-F', field + '=@' + path]
    if kind == 'clip':
        cmd += ['-F', 'supports_streaming=true']
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=120)
        return '"ok":true' in (r.stdout or '').replace(' ', '')
    except Exception:
        return False

def preview_caption(kind):
    st = read_state()
    health = dict()
    for path in ('relay_out.log', 'stream.log', 'mv.log'):
        if os.path.exists(path) and os.path.getsize(path) > 0:
            health = parse_log(path)
            if health:
                break
    try:
        from zoneinfo import ZoneInfo
        from datetime import datetime
        now_txt = datetime.now(ZoneInfo('Africa/Cairo')).strftime('%H:%M:%S')
    except Exception:
        now_txt = time.strftime('%H:%M:%S', time.gmtime()) + ' UTC'
    pic = dict(normal='طبيعية ✅', frozen='مجمدة ❄️', black='سوداء ⬛').get(st.get('PICTURE') or 'normal', st.get('PICTURE') or '?')
    aud = dict(normal='طبيعي ✅', silent='صامت 🔇').get(st.get('AUDIO') or 'normal', st.get('AUDIO') or '?')
    title = '🎬 <b>كليب من البث (آخر 10 ثواني): ' if kind == 'clip' else '📸 <b>معاينة البث: '
    lines = [title + html.escape(channel_name) + '</b>',
             '🕐 الوقت: <b>' + now_txt + '</b> | 🎯 الجودة: <b>' + html.escape(str(st.get('QUALITY_NOW') or '?')) + '</b>',
             '⚡ وضع التأخير: <b>' + html.escape(lat_txt or '?') + '</b>',
             '🖼️ الصورة: <b>' + pic + '</b> | 🔊 الصوت: <b>' + aud + '</b>']
    extra = []
    if health.get('bitrate'):
        extra.append('📶 البيتريت: <b>' + html.escape(str(health.get('bitrate'))) + '</b>')
    if health.get('speed') is not None:
        extra.append('السرعة: <b>' + ('%.2fx' % float(health.get('speed'))) + '</b>')
    if extra:
        lines.append(' | '.join(extra))
    return '\n'.join(lines)

def preview_segments():
    segs = []
    for path in glob.glob('preview_segments/seg*.ts'):
        try:
            if os.path.getsize(path) > 10240:
                segs.append((os.path.getmtime(path), path))
        except Exception:
            pass
    segs.sort()
    return [p for _, p in segs]

def capture_photo():
    segs = preview_segments()
    if not segs:
        return None
    for src in reversed(segs[-2:]):
        try:
            r = subprocess.run(['ffmpeg', '-hide_banner', '-loglevel', 'error', '-i', src,
                                '-vf', 'thumbnail=100,scale=854:-2,format=yuvj420p',
                                '-frames:v', '1', '-q:v', '4', '-y', 'preview_snap.jpg'],
                               capture_output=True, timeout=30)
            if r.returncode == 0 and os.path.exists('preview_snap.jpg') and os.path.getsize('preview_snap.jpg') > 1024:
                return 'preview_snap.jpg'
        except Exception:
            pass
    return None

def capture_clip():
    segs = preview_segments()
    if not segs:
        return None
    chosen = segs[-5:]
    try:
        with open('preview_joined.ts', 'wb') as out:
            for src in chosen:
                with open(src, 'rb') as f:
                    while True:
                        chunk = f.read(262144)
                        if not chunk:
                            break
                        out.write(chunk)
        dur = 0.0
        r = subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'format=duration',
                            '-of', 'csv=p=0', 'preview_joined.ts'],
                           capture_output=True, text=True, timeout=20)
        try:
            dur = float((r.stdout or '0').strip() or 0)
        except Exception:
            dur = 0.0
        if dur < 3:
            return None
        ss = max(0.0, dur - 10)
        r = subprocess.run(['ffmpeg', '-hide_banner', '-loglevel', 'error',
                            '-ss', ('%.2f' % ss), '-i', 'preview_joined.ts', '-t', '10',
                            '-map', '0:v:0', '-map', '0:a:0?',
                            '-vf', 'scale=min(1280\\,iw):-2',
                            '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '24',
                            '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '96k',
                            '-movflags', '+faststart', '-y', 'preview_clip.mp4'],
                           capture_output=True, timeout=90)
        if r.returncode == 0 and os.path.exists('preview_clip.mp4') and os.path.getsize('preview_clip.mp4') > 10240:
            return 'preview_clip.mp4'
    except Exception:
        pass
    return None

last_preview_req = ''
def handle_preview():
    global last_preview_req
    code, info = api('GET', 'PREVIEW_REQUEST')
    if code != 200:
        return
    try:
        txt = base64.b64decode(info.get('content', '')).decode('utf-8', 'replace')
    except Exception:
        return
    lines = [ln.strip() for ln in txt.strip().splitlines() if ln.strip()]
    if len(lines) < 2 or lines[1] not in ('photo', 'clip'):
        return
    req_id, kind = lines[0], lines[1]
    if not req_id or req_id == last_preview_req:
        return
    last_preview_req = req_id
    status = 'error'
    try:
        if not preview_segments():
            tg_send_text('📸 <b>لسه مفيش معاينة متاحة لقناة ' + html.escape(channel_name) + '</b>\nالبث لسه بيبدأ أو المقاطع لسه ما اتكونتش، جرّب بعد دقيقة.')
        else:
            path = capture_clip() if kind == 'clip' else capture_photo()
            if path and tg_send_file(kind, path, preview_caption(kind)):
                status = 'ok'
            else:
                tg_send_text('❌ <b>تعذر التقاط ' + ('الكليب' if kind == 'clip' else 'المعاينة') + ' لقناة ' + html.escape(channel_name) + '</b>\nممكن البث يكون لسه بيبدأ أو بيعيد التشغيل، جرّب تاني بعد شوية.')
    except Exception:
        pass
    resp = dict(req_id=req_id, status=status, kind=kind)
    code, info = api('GET', 'PREVIEW_RESPONSE')
    payload = dict(message='preview response [skip ci]', content=base64.b64encode(json.dumps(resp).encode()).decode())
    if code == 200 and info.get('sha'):
        payload['sha'] = info.get('sha')
    api('PUT', 'PREVIEW_RESPONSE', payload)

last_req = ''
while not os.path.exists('/tmp/stop'):
    time.sleep(10)
    handle_preview()
    code, info = api('GET', 'HEALTH_REQUEST')
    if code != 200: continue
    try: req_id = base64.b64decode(info.get('content', '')).decode().strip()
    except Exception: continue
    if not req_id or req_id == last_req: continue
    last_req = req_id
    st = read_state()
    health = {}
    for path in ('relay_out.log', 'stream.log', 'mv.log'):
        if os.path.exists(path) and os.path.getsize(path) > 0:
            health = parse_log(path)
            if health: break
    cpu = None
    try:
        ps = subprocess.run(['ps', '-eo', 'pcpu,comm'], capture_output=True, text=True, timeout=5).stdout
        total = 0.0; found = False
        for line in ps.splitlines()[1:]:
            parts = line.split()
            if len(parts) >= 2 and parts[-1] == 'ffmpeg':
                total += float(parts[0]); found = True
        if found: cpu = round(total, 1)
    except Exception: pass
    try: uptime = int(time.time()) - int(st.get('START_EPOCH') or time.time())
    except Exception: uptime = None
    try: startup_sec = int(st.get('STARTUP_SEC')) if st.get('STARTUP_SEC') else None
    except Exception: startup_sec = None
    resp = dict(req_id=req_id, quality=st.get('QUALITY_NOW'), mode=st.get('MODE'),
                src_idx=st.get('SRC_IDX'), out_count=st.get('OUT_COUNT'),
                latency_mode=st.get('LATENCY_MODE'), startup_sec=startup_sec,
                picture=st.get('PICTURE'), audio=st.get('AUDIO'),
                heal_step=st.get('HEAL_STEP'), heal_reason=st.get('HEAL_REASON'),
                uptime_sec=uptime, cpu=cpu, **health)
    code, info = api('GET', 'HEALTH_RESPONSE')
    payload = dict(message='health response [skip ci]', content=base64.b64encode(json.dumps(resp).encode()).decode())
    if code == 200 and info.get('sha'): payload['sha'] = info.get('sha')
    api('PUT', 'HEALTH_RESPONSE', payload)
PYEOF
) &

if [ "$MODE" = "multiview" ]; then
  # ===== شاشة متعددة: عدة مصادر في صورة واحدة (جنب بعض / صورة داخل صورة / شبكة 2x2) =====
  mapfile -t MV_SRC < <(printf '%s
' "$MV_URLS" | sed '/^$/d')
  MV_N=${#MV_SRC[@]}
  # v14: الخرج دايماً tee: الوجهات + فرع مقاطع المعاينة (onfail=ignore).
  # وجهة واحدة من غير onfail على فرع RTMP عشان انقطاع الوجهة يفضل يوقف
  # ffmpeg ويدخل في منطق الإصلاح زي قبل كده بالظبط.
  TEE=""
  for u in "${OUT_URLS[@]}"; do
eu=$(tee_escape "$u")
if [ "$OUT_COUNT" = "1" ]; then
  TEE="[f=flv:flvflags=no_duration_filesize]$eu"
else
  TEE="${TEE:+$TEE|}[f=flv:flvflags=no_duration_filesize:onfail=ignore]$eu"
fi
  done
  TEE="$TEE|$PREVIEW_TEE_SEG"
  OUT_SPEC=(-f tee "$TEE")
  mv_tile() {
FR=""
if [ "$MV_FRAME" = "1" ]; then
  ON=0
  if [ "$1" = "$MV_AUDIO" ]; then ON=1; fi
  FR=",drawbox@b$1=x=0:y=0:w=iw:h=ih:color=lime@0.95:t=${4:-8}:enable=$ON"
fi
echo "[$1:v]setpts=PTS-STARTPTS,fps=30,scale=$2:$3:force_original_aspect_ratio=decrease,pad=$2:$3:(ow-iw)/2:(oh-ih)/2,setsar=1${FR}[t$1]"
  }
  case "$MV_LAYOUT" in
pip)
  FC="$(mv_tile 0 1280 720 8);$(mv_tile 1 320 180 4);[t0][t1]overlay=W-w-16:H-h-16[v]" ;;
grid)
  FC="$(mv_tile 0 640 360 6);$(mv_tile 1 640 360 6)"
  if [ "$MV_N" -ge 3 ]; then FC="$FC;$(mv_tile 2 640 360 6)"; else FC="$FC;color=c=black:s=640x360:r=30[t2]"; fi
  if [ "$MV_N" -ge 4 ]; then FC="$FC;$(mv_tile 3 640 360 6)"; else FC="$FC;color=c=black:s=640x360:r=30[t3]"; fi
  FC="$FC;[t0][t1][t2][t3]xstack=inputs=4:layout=0_0|w0_0|0_h0|w0_h0[v]" ;;
*)
  FC="$(mv_tile 0 640 720 8);$(mv_tile 1 640 720 8);[t0][t1]hstack=inputs=2[v]" ;;
  esac
  MV_PRESET="veryfast"
  if [ "$MV_LAYOUT" = "grid" ]; then MV_PRESET="ultrafast"; fi
  MV_CTRL="/tmp/mv_ctrl.fifo"
  rm -f "$MV_CTRL"; mkfifo "$MV_CTRL"
  exec 7<>"$MV_CTRL"
  NOSTDIN=(-nostdin)
  if [ "$MV_AUTO" = "1" ]; then
NOSTDIN=()
echo "CmltcG9ydCBvcywgc3lzLCB0aW1lLCByZSwganNvbiwgdGhyZWFkaW5nLCB1cmxsaWIucmVxdWVzdCwgdXJsbGliLnBhcnNlCk4gPSBpbnQoc3lzLmFyZ3ZbMV0pOyBERUZBVUxUID0gaW50KHN5cy5hcmd2WzJdKTsgV0QgPSBzeXMuYXJndlszXTsgQ1RSTCA9IHN5cy5hcmd2WzRdClRIUkVTSCA9IGZsb2F0KG9zLmVudmlyb24uZ2V0KCdERVRfVEhSRVNIJywgJzgnKSk7IEhPTEQgPSBmbG9hdChvcy5lbnZpcm9uLmdldCgnREVUX0hPTEQnLCAnMjAnKSk7IE1BWEhPTEQgPSBmbG9hdChvcy5lbnZpcm9uLmdldCgnREVUX01BWEhPTEQnLCAnNDUnKSkKV0FSTVVQID0gZmxvYXQob3MuZW52aXJvbi5nZXQoJ0RFVF9XQVJNVVAnLCAnNDAnKSk7IE1JTkxFVkVMID0gZmxvYXQob3MuZW52aXJvbi5nZXQoJ0RFVF9NSU5MRVZFTCcsICctMzgnKSk7IENPT0xET1dOID0gZmxvYXQob3MuZW52aXJvbi5nZXQoJ0RFVF9DT09MRE9XTicsICcxMCcpKQpCT1QgPSBvcy5lbnZpcm9uLmdldCgnQk9UX1RPS0VOJywgJycpOyBDSEFUID0gb3MuZW52aXJvbi5nZXQoJ0NIQVRfSUQnLCAnJyk7IEZSQU1FID0gb3MuZW52aXJvbi5nZXQoJ0RFVF9GUkFNRScsICcwJykgPT0gJzEnClJYID0gcmUuY29tcGlsZShyJ1JNU19sZXZlbD0oLT9bMC05Ll0rfC1pbmZ8aW5mfG5hbiknKQpHSF9BUEkgPSBvcy5lbnZpcm9uLmdldCgnR0hfQVBJJywgJ2h0dHBzOi8vYXBpLmdpdGh1Yi5jb20nKTsgR0hfVE9LRU4gPSBvcy5lbnZpcm9uLmdldCgnR0hfVE9LRU4nLCAnJykKR0hfVVNFUiA9IG9zLmVudmlyb24uZ2V0KCdHSF9VU0VSJywgJycpOyBSRVBPID0gb3MuZW52aXJvbi5nZXQoJ1JFUE9fTkFNRScsICcnKQpFVkVOVFMgPSBbXQpkZWYgYjM2KG4pOgogICAgZCA9ICcwMTIzNDU2Nzg5YWJjZGVmZ2hpamtsbW5vcHFyc3R1dnd4eXonOyBvdXQgPSAnJwogICAgd2hpbGUgbjoKICAgICAgICBvdXQgPSBkW24gJSAzNl0gKyBvdXQ7IG4gLy89IDM2CiAgICByZXR1cm4gb3V0IG9yICcwJwpkZWYgcHVzaF9ldmVudChzcmMsIGRlbHRhKToKICAgICMgc3JjID0gc291cmNlIG51bWJlciAoMS1iYXNlZCkgdGhhdCB0b29rIHRoZSBhdWRpbywgb3IgMCB3aGVuIHRoZSBhdWRpbyB3ZW50IGJhY2sgdG8gdGhlIG1haW4gc291cmNlCiAgICBFVkVOVFMuYXBwZW5kKCclcywlZCwlZCcgJSAoYjM2KGludCh0aW1lLnRpbWUoKSkpLCBzcmMsIGludChyb3VuZChkZWx0YSkpKSkKICAgIGRlc2MgPSAnU0xUVjonICsgJzsnLmpvaW4oRVZFTlRTKQogICAgd2hpbGUgbGVuKGRlc2MpID4gMzQwIGFuZCBsZW4oRVZFTlRTKSA+IDE6CiAgICAgICAgRVZFTlRTLnBvcCgwKTsgZGVzYyA9ICdTTFRWOicgKyAnOycuam9pbihFVkVOVFMpCiAgICBkZWYgZ28oKToKICAgICAgICB0cnk6CiAgICAgICAgICAgIGlmIEdIX1RPS0VOIGFuZCBHSF9VU0VSIGFuZCBSRVBPOgogICAgICAgICAgICAgICAgcmVxID0gdXJsbGliLnJlcXVlc3QuUmVxdWVzdCgnJXMvcmVwb3MvJXMvJXMnICUgKEdIX0FQSSwgR0hfVVNFUiwgUkVQTyksIGRhdGE9anNvbi5kdW1wcyh7J2Rlc2NyaXB0aW9uJzogZGVzY30pLmVuY29kZSgpLCBtZXRob2Q9J1BBVENIJywKICAgICAgICAgICAgICAgICAgICBoZWFkZXJzPXsnQXV0aG9yaXphdGlvbic6ICd0b2tlbiAnICsgR0hfVE9LRU4sICdBY2NlcHQnOiAnYXBwbGljYXRpb24vdm5kLmdpdGh1Yitqc29uJywgJ1VzZXItQWdlbnQnOiAnU3RyZWFtQm90JywgJ0NvbnRlbnQtVHlwZSc6ICdhcHBsaWNhdGlvbi9qc29uJ30pCiAgICAgICAgICAgICAgICB1cmxsaWIucmVxdWVzdC51cmxvcGVuKHJlcSwgdGltZW91dD04KS5yZWFkKCkKICAgICAgICBleGNlcHQgRXhjZXB0aW9uIGFzIGU6CiAgICAgICAgICAgIGxvZygnZXZlbnQgbG9nIHB1c2ggZmFpbGVkOiAlcycgJSBlKQogICAgdGhyZWFkaW5nLlRocmVhZCh0YXJnZXQ9Z28sIGRhZW1vbj1UcnVlKS5zdGFydCgpCmRlZiBsb2codCk6CiAgICBwcmludCh0aW1lLnN0cmZ0aW1lKCclSDolTTolUycpLCB0LCBmbHVzaD1UcnVlKQpkZWYgbm90aWZ5KHQpOgogICAgZGVmIGdvKCk6CiAgICAgICAgdHJ5OgogICAgICAgICAgICBpZiBCT1QgYW5kIENIQVQ6CiAgICAgICAgICAgICAgICBkYXRhID0gdXJsbGliLnBhcnNlLnVybGVuY29kZSh7J2NoYXRfaWQnOiBDSEFULCAndGV4dCc6IHR9KS5lbmNvZGUoKQogICAgICAgICAgICAgICAgdXJsbGliLnJlcXVlc3QudXJsb3Blbih1cmxsaWIucmVxdWVzdC5SZXF1ZXN0KCdodHRwczovL2FwaS50ZWxlZ3JhbS5vcmcvYm90JXMvc2VuZE1lc3NhZ2UnICUgQk9ULCBkYXRhPWRhdGEpLCB0aW1lb3V0PTYpLnJlYWQoKQogICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgIHBhc3MKICAgIHRocmVhZGluZy5UaHJlYWQodGFyZ2V0PWdvLCBkYWVtb249VHJ1ZSkuc3RhcnQoKQpkZWYgbGV2ZWxzKHBhdGgpOgogICAgdHJ5OgogICAgICAgIHdpdGggb3BlbihwYXRoLCAncmInKSBhcyBmOgogICAgICAgICAgICBmLnNlZWsoMCwgMik7IHNpemUgPSBmLnRlbGwoKTsgZi5zZWVrKG1heCgwLCBzaXplIC0gNDA5NikpOyB0eHQgPSBmLnJlYWQoKS5kZWNvZGUoJ3V0Zi04JywgJ2lnbm9yZScpCiAgICBleGNlcHQgRXhjZXB0aW9uOgogICAgICAgIHJldHVybiBOb25lCiAgICBvdXQgPSBbXQogICAgZm9yIG0gaW4gUlguZmluZGFsbCh0eHQpOgogICAgICAgIHRyeToKICAgICAgICAgICAgdiA9IGZsb2F0KG0pCiAgICAgICAgZXhjZXB0IEV4Y2VwdGlvbjoKICAgICAgICAgICAgdiA9IC05MC4wCiAgICAgICAgb3V0LmFwcGVuZCgtOTAuMCBpZiAodiAhPSB2IG9yIHYgPCAtOTAgb3IgdiA9PSBmbG9hdCgnaW5mJykpIGVsc2UgdikKICAgIHJldHVybiBvdXQKZGVmIHNlbmQoayk6CiAgICB0cnk6CiAgICAgICAgd2l0aCBvcGVuKENUUkwsICd3JykgYXMgZjoKICAgICAgICAgICAgY21kcyA9ICdjYXN0cmVhbXNlbGVjdCAtMSBtYXAgJWRcbicgJSBrCiAgICAgICAgICAgIGlmIEZSQU1FOgogICAgICAgICAgICAgICAgZm9yIGkgaW4gcmFuZ2UoTik6CiAgICAgICAgICAgICAgICAgICAgY21kcyArPSAnY2RyYXdib3hAYiVkIC0xIGVuYWJsZSAlZFxuJyAlIChpLCAxIGlmIGkgPT0gayBlbHNlIDApCiAgICAgICAgICAgIGYud3JpdGUoY21kcykKICAgICAgICByZXR1cm4gVHJ1ZQogICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBlOgogICAgICAgIGxvZygnc2VuZCBmYWlsZWQ6ICVzJyAlIGUpOyByZXR1cm4gRmFsc2UKY3VyID0gREVGQVVMVDsgc2luY2UgPSAwLjA7IGxhc3Rfc3dpdGNoID0gMC4wCmhpc3QgPSBbW10gZm9yIF8gaW4gcmFuZ2UoTildOyBzdHJlYWsgPSBbMF0gKiBOOyBzdGFydCA9IHRpbWUudGltZSgpOyBzZWVuID0gWzBdICogTgpsb2coJ2RldGVjdG9yIHN0YXJ0ZWQ6IHNvdXJjZXM9JWQgZGVmYXVsdD0lZCB0aHJlc2g9JS4xZmRCIGhvbGQ9JS4wZnMgd2FybXVwPSUuMGZzJyAlIChOLCBERUZBVUxULCBUSFJFU0gsIEhPTEQsIFdBUk1VUCkpCndoaWxlIFRydWU6CiAgICB0aW1lLnNsZWVwKDEuMCk7IG5vdyA9IHRpbWUudGltZSgpCiAgICBTID0gW107IGZyZXNoID0gVHJ1ZQogICAgZm9yIGkgaW4gcmFuZ2UoTik6CiAgICAgICAgcGF0aCA9IG9zLnBhdGguam9pbihXRCwgJ2x2bF8lZC50eHQnICUgaSkKICAgICAgICB0cnk6CiAgICAgICAgICAgIHN0ID0gb3Muc3RhdChwYXRoKQogICAgICAgIGV4Y2VwdCBFeGNlcHRpb246CiAgICAgICAgICAgIFMuYXBwZW5kKE5vbmUpOyBmcmVzaCA9IEZhbHNlOyBjb250aW51ZQogICAgICAgIGlmIG5vdyAtIHN0LnN0X210aW1lID4gODogZnJlc2ggPSBGYWxzZQogICAgICAgIGlmIHN0LnN0X3NpemUgPCBzZWVuW2ldOgogICAgICAgICAgICBoaXN0W2ldID0gW107IHN0cmVha1tpXSA9IDAKICAgICAgICBzZWVuW2ldID0gc3Quc3Rfc2l6ZQogICAgICAgIHYgPSBsZXZlbHMocGF0aCkKICAgICAgICBTLmFwcGVuZChzdW0odlstNDpdKSAvIGxlbih2Wy00Ol0pIGlmIHYgZWxzZSBOb25lKQogICAgaWYgbm90IGZyZXNoIG9yIGFueSh4IGlzIE5vbmUgZm9yIHggaW4gUyk6CiAgICAgICAgaWYgY3VyICE9IERFRkFVTFQ6CiAgICAgICAgICAgIGxvZygnc3RyZWFtIHJlc3RhcnRlZC9zdGFsZSAtPiBzdGF0ZSByZXNldCcpOyBjdXIgPSBERUZBVUxUCiAgICAgICAgc3RhcnQgPSBtYXgoc3RhcnQsIG5vdyAtIFdBUk1VUCAvIDIpIGlmIEZhbHNlIGVsc2Ugc3RhcnQKICAgICAgICBjb250aW51ZQogICAgZXhjID0gW10KICAgIGZvciBpIGluIHJhbmdlKE4pOgogICAgICAgIGggPSBoaXN0W2ldCiAgICAgICAgYmFzZSA9IHNvcnRlZChoKVtsZW4oaCkgLy8gMl0gaWYgbGVuKGgpID49IDUgZWxzZSBOb25lCiAgICAgICAgZXhjLmFwcGVuZCgoU1tpXSAtIGJhc2UpIGlmIGJhc2UgaXMgbm90IE5vbmUgZWxzZSAwLjApCiAgICAgICAgaC5hcHBlbmQoU1tpXSkKICAgICAgICBpZiBsZW4oaCkgPiAxNTA6IGgucG9wKDApCiAgICB3YXJtID0gKG5vdyAtIHN0YXJ0KSA+PSBXQVJNVVAgYW5kIGFsbChsZW4oaCkgPj0gMTAgZm9yIGggaW4gaGlzdCkKICAgIGZvciBpIGluIHJhbmdlKE4pOgogICAgICAgIHN0cmVha1tpXSA9IHN0cmVha1tpXSArIDEgaWYgKHdhcm0gYW5kIGV4Y1tpXSA+PSBUSFJFU0ggYW5kIFNbaV0gPj0gTUlOTEVWRUwpIGVsc2UgMAogICAgYmVzdCA9IE5vbmUKICAgIGZvciBpIGluIHJhbmdlKE4pOgogICAgICAgIGlmIHN0cmVha1tpXSA+PSAyIGFuZCAoYmVzdCBpcyBOb25lIG9yIGV4Y1tpXSA+IGV4Y1tiZXN0XSk6IGJlc3QgPSBpCiAgICBpZiBiZXN0IGlzIG5vdCBOb25lIGFuZCBiZXN0ICE9IGN1ciBhbmQgKG5vdyAtIGxhc3Rfc3dpdGNoKSA+PSBDT09MRE9XTiBhbmQgKGN1ciA9PSBERUZBVUxUIG9yIGV4Y1tiZXN0XSA+PSBleGNbY3VyXSArIDMpOgogICAgICAgIGlmIHNlbmQoYmVzdCk6CiAgICAgICAgICAgIGxvZygnRVZFTlQ6IHNvdXJjZSAlZCBqdW1wZWQgKyUuMWYgZEIgKGxldmVsICUuMWYgZEIpIC0+IGF1ZGlvIHN3aXRjaGVkIHRvIHNvdXJjZSAlZCcgJSAoYmVzdCwgZXhjW2Jlc3RdLCBTW2Jlc3RdLCBiZXN0KSkKICAgICAgICAgICAgbm90aWZ5KCdBdXRvIGF1ZGlvOiBzd2l0Y2hlZCB0byBzb3VyY2UgJWQgKCslLjBmIGRCIGNyb3dkL2NvbW1lbnRhcnkgcGVhayknICUgKGJlc3QgKyAxLCBleGNbYmVzdF0pKQogICAgICAgICAgICBwdXNoX2V2ZW50KGJlc3QgKyAxLCBleGNbYmVzdF0pCiAgICAgICAgICAgIGN1ciA9IGJlc3Q7IHNpbmNlID0gbm93OyBsYXN0X3N3aXRjaCA9IG5vdwogICAgZWxpZiBjdXIgIT0gREVGQVVMVCBhbmQgKG5vdyAtIHNpbmNlKSA+PSBIT0xEIGFuZCAoKGV4Y1tjdXJdIDwgVEhSRVNIIC8gMi4wKSBvciAobm93IC0gc2luY2UpID49IE1BWEhPTEQpIGFuZCAobm93IC0gbGFzdF9zd2l0Y2gpID49IENPT0xET1dOOgogICAgICAgIGlmIHNlbmQoREVGQVVMVCk6CiAgICAgICAgICAgIGxvZygnY2FsbSAtPiBhdWRpbyBiYWNrIHRvIGRlZmF1bHQgc291cmNlICVkJyAlIERFRkFVTFQpCiAgICAgICAgICAgIG5vdGlmeSgnQXV0byBhdWRpbzogYmFjayB0byB0aGUgbWFpbiBzb3VyY2UgJWQnICUgKERFRkFVTFQgKyAxKSkKICAgICAgICAgICAgcHVzaF9ldmVudCgwLCAwKQogICAgICAgICAgICBjdXIgPSBERUZBVUxUOyBsYXN0X3N3aXRjaCA9IG5vdwo=" | base64 -d > mv_detector.py
export BOT_TOKEN CHAT_ID GH_TOKEN GH_USER REPO_NAME
DET_FRAME="$MV_FRAME" python3 mv_detector.py "$MV_N" "$MV_AUDIO" "$PWD" "$MV_CTRL" > mv_detector.log 2>&1 &
  fi
  MV_REPORTED=0
  LAST_ERR=0
  while true; do
if [ -f /tmp/stop ]; then exit 0; fi
HAS_A=()
INS=()
i=0
for u in "${MV_SRC[@]}"; do
  IN_ONE="$u"
  if [[ "$u" == *"youtube.com"* ]] || [[ "$u" == *"youtu.be"* ]]; then
    YT_ONE=$(yt-dlp -g --no-warnings "$u" | head -n 1)
    if [ -n "$YT_ONE" ]; then IN_ONE="$YT_ONE"; fi
  fi
  IN_ONE=$(resolve_portal_url "$IN_ONE")
  case "$u" in
    *super_live_tv_no_matches*.mp4*)
      if [ ! -s "mv_slate_$i.mp4" ]; then curl -fsSL --retry 3 -o "mv_slate_$i.mp4" "$u" >/dev/null 2>&1; fi
      if [ -s "mv_slate_$i.mp4" ]; then INS+=(-stream_loop -1 -re -i "mv_slate_$i.mp4"); else INS+=(-i "$u"); fi ;;
    *super_live_tv_no_matches*.m3u8*)
      INS+=(-stream_loop -1 -re -rw_timeout 15000000 -fflags +genpts+discardcorrupt+igndts -i "$IN_ONE") ;;
    *)
      set_hdr "$u" 1
      LIVE_OPTS=(-re "${PROXY_FF[@]}" -thread_queue_size 4096 -probesize "$MV_PROBE_SZ" -analyzeduration "$MV_PROBE_SZ")
      if [ -n "$UA" ]; then LIVE_OPTS+=(-user_agent "$UA"); fi
      if [ -n "$EXTRA_HDRS" ]; then LIVE_OPTS+=(-headers "$EXTRA_HDRS"); fi
      LIVE_OPTS+=(-rw_timeout 15000000 -reconnect 1 -reconnect_delay_max 5 -fflags +genpts+discardcorrupt+igndts -err_detect ignore_err)
      if [[ "$IN_ONE" != *".m3u8"* ]]; then LIVE_OPTS+=("${RECONNECT_EXTRA[@]}"); fi
      INS+=("${LIVE_OPTS[@]}" -i "$IN_ONE") ;;
  esac
  PROBE_U="$IN_ONE"
  if [ -s "mv_slate_$i.mp4" ] && [[ "$u" == *super_live_tv_no_matches*.mp4* ]]; then PROBE_U="mv_slate_$i.mp4"; fi
  if timeout 25 ffprobe -v error -rw_timeout 8000000 -select_streams a:0 -show_entries stream=codec_type -of csv=p=0 "$PROBE_U" 2>/dev/null | grep -q audio; then HAS_A[$i]=1; else HAS_A[$i]=0; fi
  i=$((i + 1))
done
AFC=""
AUDS=""
for ((k=0; k<MV_N; k++)); do
  if [ "${HAS_A[$k]}" = "1" ]; then
    AFC="$AFC;[$k:a]aresample=44100:async=1:first_pts=0,aformat=sample_fmts=fltp:channel_layouts=stereo,asetpts=PTS-STARTPTS[ax$k]"
  else
    AFC="$AFC;anullsrc=r=44100:cl=stereo,asetpts=PTS-STARTPTS[ax$k]"
  fi
  if [ "$MV_AUTO" = "1" ]; then
    AFC="$AFC;[ax$k]asplit=2[as$k][am$k];[am$k]asetnsamples=n=22050:p=0,astats=metadata=1:reset=1,ametadata=mode=print:key=lavfi.astats.Overall.RMS_level:file=lvl_$k.txt:direct=1,anullsink"
    AUDS="$AUDS[as$k]"
  else
    AUDS="$AUDS[ax$k]"
  fi
done
AFC="$AFC;${AUDS}astreamselect=inputs=$MV_N:map=$MV_AUDIO,aresample=async=1000:min_hard_comp=0.100000:first_pts=0,$AUD_DETECT[aout]"
> mv.log
ffmpeg "${NOSTDIN[@]}" -hide_banner "${INS[@]}" -filter_complex "$FC;[v]$VID_DETECT[vout]$AFC" -map "[vout]" -map "[aout]"   -c:v libx264 -preset "$MV_PRESET" -tune zerolatency -profile:v main -level 3.1 -b:v 2800k -maxrate 3200k -bufsize 6000k -pix_fmt yuv420p -r 30 -g "$MV_GOP" -keyint_min "$MV_GOP" -sc_threshold 0   -c:a aac -b:a 128k -ar 44100 -ac 2 -max_muxing_queue_size 16384 "${OUT_SPEC[@]}" < "$MV_CTRL" > mv.log 2>&1 &
FF_PID=$!
STARTED=$(date +%s)
LAST_FRAME=""
STALL=0
STALLED=0
while kill -0 "$FF_PID" 2>/dev/null; do
  sleep 3
  if [ -f /tmp/stop ]; then break; fi
  detect_scan mv.log
  write_health_state
  CUR_FRAME=$(tail -c 3000 mv.log | tr '' '
' | grep -o 'frame= *[0-9]*' | tail -n 1 | tr -dc '0-9')
  if [ -n "$CUR_FRAME" ] && [ -z "$FIRST_FRAME_EPOCH" ]; then FIRST_FRAME_EPOCH=$(date +%s); fi
  if [ -n "$CUR_FRAME" ] && [ "$CUR_FRAME" != "$LAST_FRAME" ]; then STALL=0; heal_healthy_tick; else STALL=$((STALL + 3)); fi
  if [ -n "$DETECT_REASON" ] && [ $(( $(date +%s) - STARTED )) -ge 20 ]; then STALLED=1; DETECT_WHY="$DETECT_REASON"; kill -9 "$FF_PID" 2>/dev/null; break; fi
  if [ -n "$CUR_FRAME" ]; then LAST_FRAME="$CUR_FRAME"; fi
  if [ "$MV_REPORTED" = "0" ] && [ -n "$CUR_FRAME" ] && [ $(( $(date +%s) - STARTED )) -ge 20 ]; then
    if [ "$IS_PREEMP" = "0" ]; then send_tg "✅ <b>نجاح البث (شاشة متعددة: ${MV_N} مصادر) 🚀</b>%0A📺 القناة: <b>${CHANNEL_NAME}</b>%0A🧩 الشكل: <b>${MV_LAYOUT}</b>%0A🔔 التحويل التلقائي للصوت: <b>${MV_AUTO}</b>%0A📡 الوجهات: <b>${OUT_COUNT}</b>%0A⚡ وضع التأخير: <b>${LAT_TXT}</b> | 🚀 أول فريم بعد <b>$((FIRST_FRAME_EPOCH - STREAM_START_EPOCH)) ثانية</b> من تشغيل المكينة%0A(البث مستقر منذ 20 ثانية)"; fi
    MV_REPORTED=1
  fi
  if [ "$STALL" -ge "$STALL_LIMIT" ]; then STALLED=1; kill -9 "$FF_PID" 2>/dev/null; break; fi
done
kill -9 "$FF_PID" 2>/dev/null
wait "$FF_PID" 2>/dev/null
if [ ! -f /tmp/stop ]; then
  RUN_T=$(( $(date +%s) - STARTED ))
  ERR_T=$(err_tail mv.log)
  echo "--- multiview ffmpeg stopped after ${RUN_T}s ---"
  tail -n 15 mv.log | tr '' '
' | sed -E 's#rtmps?://[^ ]*#rtmp://***#g; s#https?://[^ ]*#http://***#g' | tail -n 12
  NOW_E=$(date +%s)
  if [ "$IS_PREEMP" = "0" ] && [ $((NOW_E - LAST_ERR)) -ge 60 ]; then
    if [ -n "${DETECT_WHY:-}" ]; then WHY="$DETECT_WHY"; elif [ "$STALLED" = "1" ]; then WHY="تجمّد: لا إطارات منذ ${STALL_LIMIT} ثانية"; else WHY="توقف ffmpeg"; fi
    heal_advance "$WHY" "إعادة تشغيل الشاشة المتعددة"
    DETECT_WHY=""
    send_tg "⚠️ <b>شاشة متعددة (${CHANNEL_NAME}):</b> ${WHY} بعد ${RUN_T} ثانية، جاري إعادة المحاولة.%0A<code>${ERR_T:-لا توجد رسالة خطأ}</code>"
    LAST_ERR=$NOW_E
  fi
fi
sleep 2
  done
  exit 0
fi

if [ "$RELAY_MODE" = "1" ]; then
  # ===== وضع التبديل السلس: مرمّز ثابت (OUT) يقرأ من FIFO، ومغذّيات (feeders) تتبدل وراه بدون قطع RTMP =====
  FIFO="/tmp/relay_in.ts"
  rm -f "$FIFO"; mkfifo "$FIFO"
  exec 3<>"$FIFO"
  # v14: الخرج دايماً tee: الوجهات + فرع مقاطع المعاينة (onfail=ignore).
  # وجهة واحدة من غير onfail على فرع RTMP عشان انقطاع الوجهة يفضل يوقف
  # ffmpeg ويدخل في منطق الإصلاح زي قبل كده بالظبط.
  TEE=""
  for u in "${OUT_URLS[@]}"; do
eu=$(tee_escape "$u")
if [ "$OUT_COUNT" = "1" ]; then
  TEE="[f=flv:flvflags=no_duration_filesize]$eu"
else
  TEE="${TEE:+$TEE|}[f=flv:flvflags=no_duration_filesize:onfail=ignore]$eu"
fi
  done
  TEE="$TEE|$PREVIEW_TEE_SEG"
  OUT_SPEC=(-f tee "$TEE")
  if [ "$QUALITY" = "2160p" ]; then
R_SCALE="scale=3840:2160:force_original_aspect_ratio=decrease,pad=3840:2160:(ow-iw)/2:(oh-ih)/2,setsar=1,fps=30"
R_LOGO_SCALE="$LOGO_SCALE_2160"; R_OVERLAY="$LOGO_POS_2160"
R_VOPTS=(-c:v libx264 -preset ultrafast -tune zerolatency -profile:v high -level 5.1 -b:v 15000k -maxrate 17000k -bufsize 30000k -pix_fmt yuv420p -r 30 -g 60 -keyint_min 60 -sc_threshold 0)
  elif [ "$QUALITY" = "kick" ]; then
R_SCALE="scale=1920:1080:force_original_aspect_ratio=decrease,pad=1920:1080:(ow-iw)/2:(oh-ih)/2,setsar=1,fps=60"
R_LOGO_SCALE="$LOGO_SCALE_1080"; R_OVERLAY="$LOGO_POS_1080"
R_VOPTS=(-c:v libx264 -preset veryfast -tune zerolatency -profile:v high -level 4.2 -b:v 8000k -minrate 8000k -maxrate 8000k -bufsize 16000k -x264-params nal-hrd=cbr:force-cfr=1 -pix_fmt yuv420p -r 60 -g 120 -keyint_min 120 -sc_threshold 0)
  elif [ "$QUALITY" = "kick30" ]; then
R_SCALE="scale=1920:1080:force_original_aspect_ratio=decrease,pad=1920:1080:(ow-iw)/2:(oh-ih)/2,setsar=1,fps=30"
R_LOGO_SCALE="$LOGO_SCALE_1080"; R_OVERLAY="$LOGO_POS_1080"
R_VOPTS=(-c:v libx264 -preset veryfast -tune zerolatency -profile:v high -level 4.2 -b:v 6000k -minrate 6000k -maxrate 6000k -bufsize 12000k -x264-params nal-hrd=cbr:force-cfr=1 -pix_fmt yuv420p -r 30 -g 60 -keyint_min 60 -sc_threshold 0)
  elif [ "$QUALITY" = "1080p" ]; then
R_SCALE="scale=1920:1080:force_original_aspect_ratio=decrease,pad=1920:1080:(ow-iw)/2:(oh-ih)/2,setsar=1,fps=25"
R_LOGO_SCALE="$LOGO_SCALE_1080"; R_OVERLAY="$LOGO_POS_1080"
R_VOPTS=(-c:v libx264 -preset veryfast -profile:v high -level 4.1 -b:v 3500k -minrate 3500k -maxrate 3500k -bufsize 7000k -x264-params nal-hrd=cbr:force-cfr=1 -pix_fmt yuv420p -r 25 -g 50 -keyint_min 50 -sc_threshold 0 "${FPS_MODE_OPTS[@]}")
  elif [ "$QUALITY" = "copy" ] && [ "$MODE" = "no_logo" ]; then
R_SCALE=""
R_LOGO_SCALE="$LOGO_SCALE_720"; R_OVERLAY="$LOGO_POS_720"
R_VOPTS=(-c:v copy)
  else
R_SCALE="scale=1280:720:force_original_aspect_ratio=decrease,pad=1280:720:(ow-iw)/2:(oh-ih)/2,setsar=1,fps=25"
R_LOGO_SCALE="$LOGO_SCALE_720"; R_OVERLAY="$LOGO_POS_720"
R_VOPTS=(-c:v libx264 -preset veryfast -profile:v high -level 3.1 -b:v 2500k -minrate 2500k -maxrate 2500k -bufsize 5000k -x264-params nal-hrd=cbr:force-cfr=1 -pix_fmt yuv420p -r 25 -g 50 -keyint_min 50 -sc_threshold 0 "${FPS_MODE_OPTS[@]}")
  fi

  if [ "$LATENCY_MODE" = "low" ] && { [ "$QUALITY" = "1080p" ] || [ "$QUALITY" = "720p" ]; }; then
R_VOPTS+=(-tune zerolatency -g 25 -keyint_min 25)
  fi

  start_out() {
if [ "$MODE" = "logo" ]; then
  ffmpeg -nostdin -hide_banner -fflags +genpts+discardcorrupt -err_detect ignore_err -thread_queue_size 16384 -f mpegts -i "$FIFO"     -thread_queue_size 4096 -i logo.png     -filter_complex "[0:v]$VID_DETECT,${R_SCALE}[base];[1:v]${R_LOGO_SCALE}[logo];[base][logo]${R_OVERLAY}[vout]"     -map "[vout]" -map "0:a:0?" "${R_VOPTS[@]}"     -c:a aac -b:a 128k -ar 44100 -ac 2 -af "aresample=async=1000:min_hard_comp=0.100000:first_pts=0,$AUD_DETECT"     -max_muxing_queue_size 16384 "${OUT_SPEC[@]}" > relay_out.log 2>&1 &
elif [ "$QUALITY" = "copy" ] && [ "$MODE" = "no_logo" ]; then
  ffmpeg -nostdin -hide_banner -fflags +genpts+discardcorrupt -err_detect ignore_err -thread_queue_size 16384 -f mpegts -i "$FIFO"     -map 0:v:0 -map "0:a:0?" "${R_VOPTS[@]}" -tag:v 7     -c:a aac -b:a 128k -ar 44100 -ac 2 -af "aresample=async=1000:min_hard_comp=0.100000:first_pts=0,$AUD_DETECT"     -max_muxing_queue_size 16384 "${OUT_SPEC[@]}" > relay_out.log 2>&1 &
else
  ffmpeg -nostdin -hide_banner -fflags +genpts+discardcorrupt -err_detect ignore_err -thread_queue_size 16384 -f mpegts -i "$FIFO"     -map 0:v:0 -map "0:a:0?" -vf "$VID_DETECT,${R_SCALE}" "${R_VOPTS[@]}"     -c:a aac -b:a 128k -ar 44100 -ac 2 -af "aresample=async=1000:min_hard_comp=0.100000:first_pts=0,$AUD_DETECT"     -max_muxing_queue_size 16384 "${OUT_SPEC[@]}" > relay_out.log 2>&1 &
fi
OUT_PID=$!
FF_PID=$OUT_PID
  }

  start_feeder() {
FEED_OPTS=(-hide_banner "${PROXY_FF[@]}")
if [ "$LOOP_SLATE" = "1" ]; then
  FEED_OPTS+=("${LOOP_OPTS[@]}" -re -thread_queue_size 16384 -fflags +genpts+discardcorrupt+igndts -err_detect ignore_err)
  case "$IN_URL" in http*) FEED_OPTS+=(-rw_timeout 15000000) ;; esac
else
  FEED_OPTS+=(-re -thread_queue_size 16384 -probesize "$PROBE_SZ" -analyzeduration "$ANALYZE_US")
  if [ -n "$UA" ]; then FEED_OPTS+=(-user_agent "$UA"); fi
  if [ -n "$EXTRA_HDRS" ]; then FEED_OPTS+=(-headers "$EXTRA_HDRS"); fi
  FEED_OPTS+=(-rw_timeout 15000000 -reconnect 1 -reconnect_delay_max 5 -fflags +genpts+discardcorrupt+igndts -err_detect ignore_err)
  if [[ "$IN_URL" != *".m3u8"* ]]; then
    FEED_OPTS+=("${RECONNECT_EXTRA[@]}")
  fi
fi
ffmpeg -y -nostdin "${FEED_OPTS[@]}" -i "$IN_URL" -map 0:v:0 -map "0:a:0?" -c copy -f mpegts -mpegts_flags +resend_headers -muxdelay 0 -muxpreload 0 -flush_packets 1 "$FIFO" > feeder.log 2>&1 &
FEED_PID=$!
  }

  start_out
  SENT_OK=0
  while true; do
if [ -f /tmp/stop ]; then exit 0; fi
CUR_INPUT="${SRC_LIST[$SRC_IDX]}"
IN_URL="$CUR_INPUT"
if [[ "$CUR_INPUT" == *"youtube.com"* ]] || [[ "$CUR_INPUT" == *"youtu.be"* ]]; then
  YT_URL=$(yt-dlp -g --no-warnings "$CUR_INPUT" | head -n 1)
  if [ -n "$YT_URL" ]; then IN_URL="$YT_URL"; fi
fi
IN_URL=$(resolve_portal_url "$IN_URL")
set_hdr "$CUR_INPUT" "$SRC_IDX"
LOOP_OPTS=()
LOOP_SLATE=0
case "$CUR_INPUT" in
  *super_live_tv_no_matches*.mp4*)
    if [ ! -s slate_input.mp4 ]; then
      curl -fsSL --retry 3 --retry-delay 2 -o slate_input.mp4 "$CUR_INPUT" >/dev/null 2>&1
    fi
    if [ -s slate_input.mp4 ]; then
      IN_URL="slate_input.mp4"
      LOOP_OPTS=(-stream_loop -1)
      LOOP_SLATE=1
    fi
    ;;
  *super_live_tv_no_matches*.m3u8*)
    LOOP_OPTS=(-stream_loop -1)
    LOOP_SLATE=1
    ;;
esac
> feeder.log
start_feeder
LAST_FRAME=""
STALL=0
NEXT_PROBE=$(( $(date +%s) + PROBE_SECS ))
while kill -0 "$FEED_PID" 2>/dev/null; do
  sleep 3
  if [ -f /tmp/stop ]; then break; fi
  if ! kill -0 "$OUT_PID" 2>/dev/null; then
    start_out
    if [ "$IS_PREEMP" = "0" ]; then send_tg "♻️ تمت إعادة تشغيل المرمّز لقناة <b>${CHANNEL_NAME}</b>.%0A<code>$(err_tail relay_out.log)</code>"; fi
  fi
  if [ "$SENT_OK" = "0" ] && grep -q 'frame=' relay_out.log 2>/dev/null; then
    if [ -z "$FIRST_FRAME_EPOCH" ]; then FIRST_FRAME_EPOCH=$(date +%s); fi
    if [ "$IS_PREEMP" = "0" ]; then send_tg "✅ <b>نجاح البث (وضع التبديل السلس) 🚀</b>%0A📺 القناة: <b>${CHANNEL_NAME}</b>%0A📡 الوجهات: <b>${OUT_COUNT}</b>%0A🔹 السيرفر: <code>${REPO_NAME}</code>%0A⚡ وضع التأخير: <b>${LAT_TXT}</b> | 🚀 أول فريم بعد <b>$((FIRST_FRAME_EPOCH - STREAM_START_EPOCH)) ثانية</b> من تشغيل المكينة"; fi
    SENT_OK=1
  fi
  detect_scan relay_out.log
  write_health_state
  CUR_FRAME=$(tail -c 3000 feeder.log | tr '' '
' | grep -o 'size= *[0-9]*' | tail -n 1 | tr -dc '0-9')
  if [ -n "$CUR_FRAME" ] && [ "$CUR_FRAME" != "$LAST_FRAME" ]; then STALL=0; heal_healthy_tick; else STALL=$((STALL + 3)); fi
  if [ -n "$CUR_FRAME" ]; then LAST_FRAME="$CUR_FRAME"; fi
  if [ -n "$DETECT_REASON" ] && [ "$LOOP_SLATE" != "1" ]; then DETECT_WHY="$DETECT_REASON"; break; fi
  if [ "$STALL" -ge "$STALL_LIMIT" ]; then break; fi
  if [ "$SRC_IDX" != "0" ] && [ "$(date +%s)" -ge "$NEXT_PROBE" ]; then
    NEXT_PROBE=$(( $(date +%s) + PROBE_SECS ))
    if probe_primary; then
      if [ "$IS_PREEMP" = "0" ]; then send_tg "✅ <b>عاد المصدر الأساسي</b> لقناة <b>${CHANNEL_NAME}</b> وتم الرجوع له (بدون قطع اتصال RTMP)."; fi
      SRC_IDX=0
      FORCE_IDX=1
      break
    fi
  fi
done
FEED_WHY="${DETECT_WHY:-}"
DETECT_WHY=""
if [ -z "$FEED_WHY" ] && [ "$FORCE_IDX" != "1" ]; then FEED_WHY="توقف/تجمّد المصدر"; fi
kill -TERM "$FEED_PID" 2>/dev/null
sleep 0.5
kill -9 "$FEED_PID" 2>/dev/null
wait "$FEED_PID" 2>/dev/null
if [ "$FORCE_IDX" = "1" ]; then
  FORCE_IDX=0
elif [ "$SRC_COUNT" -gt 1 ]; then
  OLD_IDX=$SRC_IDX
  SRC_IDX=$(( (SRC_IDX + 1) % SRC_COUNT ))
  heal_advance "$FEED_WHY" "تبديل للمصدر الاحتياطي $(src_label "$SRC_IDX")"
elif [ "$FORCE_IDX" != "1" ] && [ -n "$FEED_WHY" ]; then
  heal_advance "$FEED_WHY" "إعادة تشغيل المصدر بتوكن جديد"
fi
sleep 1
  done
  exit 0
fi

REPORTED=0
while true; do
  if [ -f /tmp/stop ]; then exit 0; fi
  CUR_INPUT="${SRC_LIST[$SRC_IDX]}"
  IN_URL="$CUR_INPUT"
  if [[ "$CUR_INPUT" == *"youtube.com"* ]] || [[ "$CUR_INPUT" == *"youtu.be"* ]]; then
YT_URL=$(yt-dlp -g --no-warnings "$CUR_INPUT" | head -n 1)
if [ -n "$YT_URL" ]; then IN_URL="$YT_URL"; fi
  fi
  IN_URL=$(resolve_portal_url "$IN_URL")
  > stream.log
  RUN_START=$(date +%s)
  SLOW=0
  DOWNGRADE=0
  FIRST_FR_T=""
  PREV_F=0
  PREV_T=$RUN_START

  # Optional source emulation (لكل مصدر على حدة). المصادر العادية تستخدم إعدادات FFmpeg الافتراضية.
  set_hdr "$CUR_INPUT" "$SRC_IDX"

  # شاشة الانتظار (Super Live TV): تكرار مستمر بلا انقطاع.
  #  - رابط .mp4 : يُحمَّل مرة واحدة على السيرفر ثم يُكرَّر محلياً (الأثبت).
  #  - رابط .m3u8: يُكرَّر مباشرة بـ -stream_loop بدون خيارات reconnect (تعلّق مع HLS).
  LOOP_OPTS=()
  LOOP_SLATE=0
  case "$CUR_INPUT" in
*super_live_tv_no_matches*.mp4*)
  if [ ! -s slate_input.mp4 ]; then
    curl -fsSL --retry 3 --retry-delay 2 -o slate_input.mp4 "$CUR_INPUT" >/dev/null 2>&1
  fi
  if [ -s slate_input.mp4 ]; then
    IN_URL="slate_input.mp4"
    LOOP_OPTS=(-stream_loop -1)
    LOOP_SLATE=1
  fi
  ;;
*super_live_tv_no_matches*.m3u8*)
  LOOP_OPTS=(-stream_loop -1)
  LOOP_SLATE=1
  ;;
  esac

  HDR_OPTS=()
  if [ -n "$UA" ]; then
HDR_OPTS+=(-user_agent "$UA")
  fi
  if [ -n "$EXTRA_HDRS" ]; then
HDR_OPTS+=(-headers "$EXTRA_HDRS")
  fi

  IN_OPTS=(
"${LOOP_OPTS[@]}"
"${PROXY_FF[@]}"
-hide_banner
-re
-thread_queue_size 16384
-probesize "$PROBE_SZ" -analyzeduration "$ANALYZE_US"
"${HDR_OPTS[@]}"
-rw_timeout 15000000
-reconnect 1 "${RECONNECT_EXTRA[@]}"
-reconnect_delay_max 5
-fflags +genpts+discardcorrupt+igndts -err_detect ignore_err
  )

  if [ "$LOOP_SLATE" = "1" ]; then
IN_OPTS=(
  "${LOOP_OPTS[@]}"
  -hide_banner
  -re
  -thread_queue_size 16384
  -fflags +genpts+discardcorrupt+igndts -err_detect ignore_err
)
case "$IN_URL" in
  http*) IN_OPTS+=(-rw_timeout 15000000) ;;
esac
  fi

  OUT_OPTS=(
-c:a aac -b:a 128k -ar 44100 -ac 2
-af "aresample=async=1000:min_hard_comp=0.100000:first_pts=0,$AUD_DETECT"
-avoid_negative_ts make_zero
-max_muxing_queue_size 16384
-f tee
  )
  # v14: وجهة RTMP + فرع مقاطع المعاينة، بنفس خيارات RTMP اللي كانت في OUT_OPTS
  NORMAL_TEE="[f=flv:flvflags=no_duration_filesize:rtmp_live=live:rtmp_buffer=$RTMP_BUF]$(tee_escape "$OUTPUT_URL")|$PREVIEW_TEE_SEG"

  if [ "$QUALITY_NOW" = "720p" ]; then
SCALE_OPTS="scale=1280:720:force_original_aspect_ratio=decrease,pad=1280:720:(ow-iw)/2:(oh-ih)/2,setsar=1,fps=25"
LOGO_SCALE="$LOGO_SCALE_720"
OVERLAY_POS="$LOGO_POS_720"
V_OPTS=(-c:v libx264 -preset veryfast -profile:v high -level 3.1 -b:v 2500k -minrate 2500k -maxrate 2500k -bufsize 5000k -x264-params nal-hrd=cbr:force-cfr=1 -pix_fmt yuv420p -r 25 -g 50 -keyint_min 50 -sc_threshold 0 "${FPS_MODE_OPTS[@]}")
  elif [ "$QUALITY_NOW" = "copy" ] && [ "$MODE" = "no_logo" ]; then
SCALE_OPTS=""
LOGO_SCALE=""
OVERLAY_POS=""
V_OPTS=(-c:v copy)
  elif [ "$QUALITY_NOW" = "kick" ]; then
SCALE_OPTS="scale=1920:1080:force_original_aspect_ratio=decrease,pad=1920:1080:(ow-iw)/2:(oh-ih)/2,setsar=1,fps=60"
LOGO_SCALE="$LOGO_SCALE_1080"
OVERLAY_POS="$LOGO_POS_1080"
V_OPTS=(-c:v libx264 -preset veryfast -tune zerolatency -profile:v high -level 4.2 -b:v 8000k -minrate 8000k -maxrate 8000k -bufsize 16000k -x264-params nal-hrd=cbr:force-cfr=1 -pix_fmt yuv420p -r 60 -g 120 -keyint_min 120 -sc_threshold 0)
  elif [ "$QUALITY_NOW" = "kick30" ]; then
SCALE_OPTS="scale=1920:1080:force_original_aspect_ratio=decrease,pad=1920:1080:(ow-iw)/2:(oh-ih)/2,setsar=1,fps=30"
LOGO_SCALE="$LOGO_SCALE_1080"
OVERLAY_POS="$LOGO_POS_1080"
V_OPTS=(-c:v libx264 -preset veryfast -tune zerolatency -profile:v high -level 4.2 -b:v 6000k -minrate 6000k -maxrate 6000k -bufsize 12000k -x264-params nal-hrd=cbr:force-cfr=1 -pix_fmt yuv420p -r 30 -g 60 -keyint_min 60 -sc_threshold 0)
  elif [ "$QUALITY_NOW" = "2160p" ]; then
SCALE_OPTS="scale=3840:2160:force_original_aspect_ratio=decrease,pad=3840:2160:(ow-iw)/2:(oh-ih)/2,setsar=1,fps=30"
LOGO_SCALE="$LOGO_SCALE_2160"
OVERLAY_POS="$LOGO_POS_2160"
V_OPTS=(-c:v libx264 -preset ultrafast -tune zerolatency -profile:v high -level 5.1 -b:v 15000k -maxrate 17000k -bufsize 30000k -pix_fmt yuv420p -r 30 -g 60 -keyint_min 60 -sc_threshold 0)
  else
SCALE_OPTS="scale=1920:1080:force_original_aspect_ratio=decrease,pad=1920:1080:(ow-iw)/2:(oh-ih)/2,setsar=1,fps=25"
LOGO_SCALE="$LOGO_SCALE_1080"
OVERLAY_POS="$LOGO_POS_1080"
V_OPTS=(-c:v libx264 -preset veryfast -profile:v high -level 4.1 -b:v 3500k -minrate 3500k -maxrate 3500k -bufsize 7000k -x264-params nal-hrd=cbr:force-cfr=1 -pix_fmt yuv420p -r 25 -g 50 -keyint_min 50 -sc_threshold 0 "${FPS_MODE_OPTS[@]}")
  fi

  if [ "$LATENCY_MODE" = "low" ] && { [ "$QUALITY_NOW" = "1080p" ] || [ "$QUALITY_NOW" = "720p" ]; }; then
V_OPTS+=(-tune zerolatency -g 25 -keyint_min 25)
  fi

  if [ "$MODE" = "logo" ]; then
ffmpeg "${IN_OPTS[@]}" -i "$IN_URL" \
  -thread_queue_size 4096 -i "logo.png" \
  -filter_complex "[0:v]$VID_DETECT,${SCALE_OPTS}[base];[1:v]${LOGO_SCALE}[logo];[base][logo]${OVERLAY_POS}[vout]" -map "[vout]" -map "0:a:0?" \
  "${V_OPTS[@]}" \
  "${OUT_OPTS[@]}" \
  "$NORMAL_TEE" > stream.log 2>&1 &
  else
if [ "$QUALITY_NOW" = "copy" ]; then
  ffmpeg "${IN_OPTS[@]}" -i "$IN_URL" \
    -map 0:v:0 -map "0:a:0?" -c:v copy -tag:v 7 \
    "${OUT_OPTS[@]}" \
    "$NORMAL_TEE" > stream.log 2>&1 &
else
  ffmpeg "${IN_OPTS[@]}" -i "$IN_URL" \
    -map 0:v:0 -map "0:a:0?" -vf "$VID_DETECT,${SCALE_OPTS}" \
    "${V_OPTS[@]}" \
    "${OUT_OPTS[@]}" \
    "$NORMAL_TEE" > stream.log 2>&1 &
fi
  fi

  FF_PID=$!
  sleep 8
  if kill -0 "$FF_PID" 2>/dev/null; then
if grep -qE 'frame=|fps=' stream.log; then
  if [ -z "$FIRST_FRAME_EPOCH" ]; then FIRST_FRAME_EPOCH=$(date +%s); fi
  if [ $REPORTED -eq 0 ] && [ "$IS_PREEMP" = "0" ]; then
    send_tg "✅ <b>نجاح البث! تم بدء بث الإطارات بنجاح 🚀</b>%0A📺 القناة: <b>${CHANNEL_NAME}</b>%0A🔹 السيرفر: <code>${REPO_NAME}</code>%0A🎯 الجودة: <b>${QUALITY}</b>%0A⚡ وضع التأخير: <b>${LAT_TXT}</b> | 🚀 أول فريم بعد <b>$((FIRST_FRAME_EPOCH - STREAM_START_EPOCH)) ثانية</b> من تشغيل المكينة"
    REPORTED=1
  fi
else
  sleep 4
  if grep -qE 'frame=|fps=' stream.log; then
    if [ -z "$FIRST_FRAME_EPOCH" ]; then FIRST_FRAME_EPOCH=$(date +%s); fi
    if [ $REPORTED -eq 0 ] && [ "$IS_PREEMP" = "0" ]; then
      send_tg "✅ <b>نجاح البث! البث مستقر الآن 🚀</b>%0A📺 القناة: <b>${CHANNEL_NAME}</b>%0A🔹 السيرفر: <code>${REPO_NAME}</code>%0A🎯 الجودة: <b>${QUALITY}</b>%0A⚡ وضع التأخير: <b>${LAT_TXT}</b> | 🚀 أول فريم بعد <b>$((FIRST_FRAME_EPOCH - STREAM_START_EPOCH)) ثانية</b> من تشغيل المكينة"
      REPORTED=1
    fi
  else
    if [ $REPORTED -eq 0 ] && [ "$IS_PREEMP" = "0" ]; then
      ERR=$(grep -iE 'error|failed|cannot|connection refused|refused|403|404' stream.log | tail -n 2 | tr '
' ' ' | cut -c 1-200)
      if [ -z "$ERR" ]; then ERR=$(tail -n 3 stream.log | tr '
' ' ' | cut -c 1-200); fi
      echo "--- stream.log tail (no frames after 12s) ---"; tail -n 20 stream.log | tr '' '
' | tail -n 20
      send_tg "❌ <b>تنبيه (لم يتم استقبال إطارات بعد):</b>%0A<code>${ERR:-No frames detected}</code>"
      REPORTED=1
    fi
  fi
fi
LAST_FRAME=""
STALL=0
STALLED=0
NEXT_PROBE=$(( $(date +%s) + PROBE_SECS ))
while kill -0 "$FF_PID" 2>/dev/null; do
  sleep 5
  if [ -f /tmp/stop ]; then break; fi
  detect_scan stream.log
  write_health_state
  if [ -n "$DETECT_REASON" ] && [ "$LOOP_SLATE" != "1" ] && [ $(( $(date +%s) - RUN_START )) -ge 20 ]; then
    STALLED=1; DETECT_WHY="$DETECT_REASON"; kill -9 "$FF_PID" 2>/dev/null; break
  fi
  if [ "$AUTO_DOWN" = "1" ] && { [ "$QUALITY_NOW" = "2160p" ] || [ "$QUALITY_NOW" = "1080p" ] || [ "$QUALITY_NOW" = "kick" ] || [ "$QUALITY_NOW" = "kick30" ]; }; then
    CUR_F=$(tail -c 3000 stream.log | tr '' '
' | grep -o 'frame= *[0-9]*' | tail -n 1 | tr -dc '0-9')
    NOW_G=$(date +%s)
    if [ -n "$CUR_F" ] && [ "$CUR_F" -gt 0 ]; then
      if [ -z "$FIRST_FR_T" ]; then FIRST_FR_T=$NOW_G; PREV_F=$CUR_F; PREV_T=$NOW_G; fi
      if [ "$NOW_G" -gt "$PREV_T" ]; then
        case "$QUALITY_NOW" in kick) TFPS=60 ;; 1080p|720p) TFPS=25 ;; *) TFPS=30 ;; esac
        SPD=$(awk -v df="$((CUR_F - PREV_F))" -v dt="$((NOW_G - PREV_T))" -v fps="$TFPS" 'BEGIN{printf "%.2f", df / (dt * fps)}')
        if [ $((NOW_G - FIRST_FR_T)) -ge "$SLOW_WARMUP" ] && awk -v s="$SPD" 'BEGIN{exit !(s >= 0.05 && s < 0.85)}'; then SLOW=$((SLOW + NOW_G - PREV_T)); else SLOW=0; fi
        PREV_F=$CUR_F; PREV_T=$NOW_G
      fi
    fi
    if [ "$SLOW" -ge "$SLOW_LIMIT" ]; then
      CPU_P=$(ps -o %cpu= -p "$FF_PID" 2>/dev/null | tr -dc '0-9.')
      CORES=$(nproc 2>/dev/null || echo 1)
      if [ -n "$CPU_P" ] && awk -v c="$CPU_P" -v n="$CORES" 'BEGIN{exit !(c >= n * 70)}'; then
        DOWNGRADE=1; FORCE_IDX=1; kill -9 "$FF_PID" 2>/dev/null; break
      else
        if [ "$SLOW_NOTED" = "0" ] && [ "$IS_PREEMP" = "0" ]; then
          send_tg "ℹ️ <b>${CHANNEL_NAME}:</b> البث أبطأ من الوقت الحقيقي (${SPD}x) لكن معالج المكينة مش مشغول (${CPU_P:-?}% من ${CORES} نواة)، يعني المصدر أو الشبكة هما البطء، فمنزلتش الجودة. جرّب مصدر تاني أو أضف مصدر احتياطي."
        fi
        SLOW_NOTED=1
        SLOW=0
      fi
    fi
  fi
  # v11: كشف توقف الإطارات حتى مع مصدر واحد (كان للمصادر الاحتياطية بس)،
  # عشان المصدر المتجمد يعيد التشغيل أو يبدّل للاحتياطي بدل ما يفضل واقف.
  CUR_FRAME=$(tail -c 3000 stream.log | tr '' '
' | grep -o 'frame= *[0-9]*' | tail -n 1 | tr -dc '0-9')
  if [ -n "$CUR_FRAME" ] && [ "$CUR_FRAME" != "$LAST_FRAME" ]; then
    STALL=0; heal_healthy_tick
  else
    STALL=$((STALL + 5))
  fi
  if [ -n "$CUR_FRAME" ]; then LAST_FRAME="$CUR_FRAME"; fi
  if [ "$STALL" -ge "$STALL_LIMIT" ]; then
    STALLED=1
    kill -9 "$FF_PID" 2>/dev/null
    break
  fi
  if [ "$SRC_COUNT" -gt 1 ]; then
    if [ "$SRC_IDX" != "0" ] && [ "$(date +%s)" -ge "$NEXT_PROBE" ]; then
      NEXT_PROBE=$(( $(date +%s) + PROBE_SECS ))
      if probe_primary; then
        if [ "$IS_PREEMP" = "0" ]; then send_tg "✅ <b>عاد المصدر الأساسي</b> لقناة <b>${CHANNEL_NAME}</b> وتم الرجوع له."; fi
        SRC_IDX=0
        FORCE_IDX=1
        kill -9 "$FF_PID" 2>/dev/null
        break
      fi
    fi
  fi
done
wait "$FF_PID" 2>/dev/null
  else
if [ $REPORTED -eq 0 ] && [ "$IS_PREEMP" = "0" ]; then
  ERR=$(grep -iE 'error|failed|cannot|connection refused|refused|403|404' stream.log | tail -n 2 | tr '
' ' ' | cut -c 1-200)
  if [ -z "$ERR" ]; then ERR=$(tail -n 4 stream.log | tr '
' ' ' | cut -c 1-200); fi
  send_tg "❌ <b>فشل بث (${CHANNEL_NAME}):</b>%0A<code>${ERR:-Process exited}</code>"
  REPORTED=1
fi
  fi
  if [ "$FORCE_IDX" = "1" ]; then
FORCE_IDX=0
  elif [ "$SRC_COUNT" -gt 1 ]; then
OLD_IDX=$SRC_IDX
SRC_IDX=$(( (SRC_IDX + 1) % SRC_COUNT ))
if [ -n "${DETECT_WHY:-}" ]; then WHY="$DETECT_WHY"; elif [ "$STALLED" = "1" ]; then WHY="تجمّد المصدر (لا إطارات منذ ${STALL_LIMIT} ثانية)"; elif grep -qiE 'connection refused|rtmp.*(error|failed)|broken pipe' stream.log 2>/dev/null; then WHY="انقطاع الوجهة"; else WHY="توقف المصدر"; fi
heal_advance "$WHY" "تبديل للمصدر الاحتياطي $(src_label "$SRC_IDX")"
  elif [ "$FORCE_IDX" != "1" ]; then
if [ -n "${DETECT_WHY:-}" ]; then WHY="$DETECT_WHY"; elif [ "$STALLED" = "1" ]; then WHY="تجمّد المصدر (لا إطارات منذ ${STALL_LIMIT} ثانية)"; elif grep -qiE 'connection refused|rtmp.*(error|failed)|broken pipe' stream.log 2>/dev/null; then WHY="انقطاع الوجهة"; else WHY="توقف المصدر"; fi
heal_advance "$WHY" "إعادة تشغيل بتوكن جديد"
  fi
  DETECT_WHY=""
  if [ "$DOWNGRADE" = "1" ]; then
OLD_Q="$QUALITY_NOW"
case "$QUALITY_NOW" in
  2160p) QUALITY_NOW="1080p" ;;
  kick) QUALITY_NOW="kick30" ;;
  *) QUALITY_NOW="720p" ;;
esac
HEAL_STEP=2; heal_advance "المكينة مش لاحقة $OLD_Q (السرعة ${SPD}x)" "تخفيض الجودة إلى $QUALITY_NOW"
  fi
  sleep 2
done
