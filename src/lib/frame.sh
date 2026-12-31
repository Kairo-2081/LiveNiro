# shellcheck shell=bash
# Console recordings are framed like an app window before encoding: rounded corners, a title bar
# with the project's name, a soft shadow, all on a dark backdrop with a faint blue glow.
# A bare terminal grab looked like a screenshot of a black rectangle once it sat in a README.

# frame_terminal <raw in> <raw out> <title>
# Writes a framed copy of the recording and returns 0, or returns 1 (and writes nothing usable)
# if anything fails, so the caller keeps the unframed clip.
frame_terminal() {
  local in="$1" out="$2" title="$3"
  local w h pad=44 bar=38 r=12 cw ch font
  read -r w h < <(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of csv=p=0 "$in" | tr ',' ' ')
  [ -n "${w:-}" ] && [ -n "${h:-}" ] || { warn "Couldn't read the recording's size; leaving it unframed."; return 1; }
  # Even sizes keep yuv420p happy.
  cw=$(( (w + 2 * pad + 1) / 2 * 2 )); ch=$(( (h + bar + 2 * pad + 1) / 2 * 2 ))
  font="$(fc-match -f '%{file}' 'DejaVu Sans:bold' 2>/dev/null || true)"
  printf '%s' "$title" >"$LN_TMP/frame-title.txt"

  local bg="$LN_TMP/frame-bg.png" mask="$LN_TMP/frame-mask.png" shadow="$LN_TMP/frame-shadow.png"
  local ww=$w wh=$(( h + bar )) wx=$pad wy=$pad

  # Backdrop: near-black with a soft blue glow above the window.
  ffmpeg -nostdin -loglevel error -y -f lavfi -i "color=c=black:s=${cw}x${ch}" -frames:v 1 -vf \
    "format=rgb24,geq=r='6+14*exp(-((X-W/2)*(X-W/2)/(2*(W*0.42)*(W*0.42))+(Y-H*0.28)*(Y-H*0.28)/(2*(H*0.5)*(H*0.5))))':g='7+20*exp(-((X-W/2)*(X-W/2)/(2*(W*0.42)*(W*0.42))+(Y-H*0.28)*(Y-H*0.28)/(2*(H*0.5)*(H*0.5))))':b='10+44*exp(-((X-W/2)*(X-W/2)/(2*(W*0.42)*(W*0.42))+(Y-H*0.28)*(Y-H*0.28)/(2*(H*0.5)*(H*0.5))))'" \
    "$bg" || { warn "Couldn't draw the window frame; leaving the recording unframed."; return 1; }

  # Rounded-rectangle mask for the window, with a one-pixel soft edge.
  local d="min(min(X,W-1-X),min(Y,H-1-Y))"
  local corner="if(lt(X,$r)*lt(Y,$r),hypot($r-X,$r-Y),if(gt(X,W-1-$r)*lt(Y,$r),hypot(X-(W-1-$r),$r-Y),if(lt(X,$r)*gt(Y,H-1-$r),hypot($r-X,Y-(H-1-$r)),if(gt(X,W-1-$r)*gt(Y,H-1-$r),hypot(X-(W-1-$r),Y-(H-1-$r)),0))))"
  ffmpeg -nostdin -loglevel error -y -f lavfi -i "color=c=black:s=${ww}x${wh}" -frames:v 1 -vf \
    "format=gray,geq=lum='if(gt($corner,0),255*clip($r+0.5-$corner,0,1),if(lt($d,0),0,255))'" "$mask" \
    || { warn "Couldn't draw the window frame; leaving the recording unframed."; return 1; }

  # Shadow: the mask, blurred and offset down a little.
  ffmpeg -nostdin -loglevel error -y -i "$mask" -vf "pad=w=iw+80:h=ih+80:x=40:y=40:color=black,boxblur=22:2" "$shadow" \
    || { warn "Couldn't draw the window frame; leaving the recording unframed."; return 1; }

  # Title bar on top of the terminal: three dots on the left, the project's name in the middle.
  local tb="drawbox=x=0:y=0:w=iw:h=${bar}:color=0x161a22:t=fill,drawbox=x=0:y=$((bar - 1)):w=iw:h=1:color=0x262c36:t=fill"
  local dots=""
  if [ -n "$font" ]; then
    dots=",drawtext=fontfile=${font}:text='●':fontsize=15:fontcolor=0xff5f57:x=16:y=$(( (bar - 15) / 2 )),drawtext=fontfile=${font}:text='●':fontsize=15:fontcolor=0xfebc2e:x=38:y=$(( (bar - 15) / 2 )),drawtext=fontfile=${font}:text='●':fontsize=15:fontcolor=0x28c840:x=60:y=$(( (bar - 15) / 2 ))"
    dots+=",drawtext=fontfile=${font}:textfile=${LN_TMP}/frame-title.txt:fontsize=14:fontcolor=0x9aa2b1:x=(w-text_w)/2:y=(${bar}-text_h)/2"
  fi

  local dur
  dur="$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$in")"
  ffmpeg -nostdin -loglevel error -y -loop 1 -i "$bg" -loop 1 -i "$shadow" -loop 1 -i "$mask" -i "$in" -filter_complex "
    [3:v]pad=w=iw:h=ih+${bar}:x=0:y=${bar}:color=0x0b0d12,${tb}${dots},format=rgba[win];
    [2:v]format=gray[m];
    [win][m]alphamerge[rounded];
    [1:v]format=gray,lutyuv=y='val*0.85'[sa];
    color=c=black:s=$((ww + 80))x$((wh + 80)),format=rgba[sb];
    [sb][sa]alphamerge[shadowl];
    [0:v]format=rgba[b1];
    [b1][shadowl]overlay=x=$((wx - 40)):y=$((wy - 40 + 14)):shortest=0[withsh];
    [withsh][rounded]overlay=x=${wx}:y=${wy}:shortest=1,format=yuv420p[v]" \
    -map "[v]" -t "$dur" -r "$(ffprobe -v error -select_streams v:0 -show_entries stream=r_frame_rate -of csv=p=0 "$in")" -c:v libx264 -preset veryfast -crf 18 -pix_fmt yuv420p "$out" \
    || { rm -f "$out"; warn "Couldn't frame the recording; leaving it unframed."; return 1; }
  info "Framed the console window (${cw}x${ch})."
}
