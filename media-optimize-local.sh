#!/bin/bash
IFS="
"
#media-optimize

folder=${1:-"."}

cd "${folder}" || exit

#jpeg
p_jpeg_loop() {
	quality=$(identify -verbose "${p}" | grep "Quality" | sed -e "s/.*Quality: //g")
	if [[ ! -s ${quality} ]]; then
		quality="76"
	fi
	if [[ -n ${quality} ]]; then
		keep_compressing_picture=1
		while [[ ${keep_compressing_picture} -gt 0 ]]; do
			j=$(nice -n 15 jpegoptim -m "${quality}" "${p}")
			echo "${j}"
			jr=$(echo "${j}" | grep -e "[OK]" | grep -e ", optimized.")
			if [[ -z ${jr} ]]; then
				keep_compressing_picture=0
			fi
		done
	fi
	#until grep -q -e "[OK]" -e ", skipped." <<<"${j}" || [[ -z "${j}" ]]; do
	#j=$(nice -n 15 jpegoptim -m "${quality}" "${p}")
	#echo "${j}" #&>/dev/null
	#done
}
while read -r p; do
	p_jpeg_loop "${p}" & #&>/dev/null &
	if [[ $(jobs -r -p | wc -l) -ge $(getconf _NPROCESSORS_ONLN) ]]; then
		wait -n
	fi
done < <(find . -type f -iname "*.jp*" \( -size +10k \))
wait

#gif
q_gif_loop() {
	nice -n 15 gifsicle --batch -O3 --lossy=80 --colors=255 "${q}" #&>/dev/null
}
while read -r q; do
	q_gif_loop "${q}" & #&>/dev/null &
	if [[ $(jobs -r -p | wc -l) -ge $(getconf _NPROCESSORS_ONLN) ]]; then
		wait -n
	fi
done < <(find . -type f -iname "*.gif" \( -size +100k \))
wait

q_gif_recompress_loop() {
	while [[ $(stat -c%s "${p}" 2>/dev/null || echo "0") -ge 512000 ]]; do
		frameamount=$(($(exiftool -b -FrameCount "${p}" || 1) - 1))
		nice -n 15 gifsicle "${p}" $(seq -f "#%g" 0 2 "${frameamount}") -O3 --lossy=80 --colors=255 -o "${p}" #&>/dev/null
	done
}
while read -r p; do
	q_gif_recompress_loop "${p}" &
	if [[ $(jobs -r -p | wc -l) -ge $(getconf _NPROCESSORS_ONLN) ]]; then
		wait -n
	fi
done < <(find . -type f -size +500k \( -iname "*-320.gif" -or -iname "*-80.gif" -or -iname "*-48.gif" \))
wait

#png
r_png_loop() {
	nice -n 15 oxipng -o max "${r}" #&>/dev/null
}
while read -r r; do
	r_png_loop "${r}" & #&>/dev/null &
	if [[ $(jobs -r -p | wc -l) -ge $(getconf _NPROCESSORS_ONLN) ]]; then
		wait -n
	fi
done < <(find . -type f -iname "*.png" -size +100k)
wait

#webp
s_webp_loop() {
	keep_compressing_picture=1
	while [[ ${keep_compressing_picture} -gt 0 ]]; do
		#If file is not animated
		if [[ -f ${s} ]]; then
			#if [[ -z $(grep -o -a -e "ANIM" -e "ANMF" "${s}") ]]; then
			if ! grep -q -o -a -e "ANIM" -e "ANMF" "${s}"; then
				ts=$(date +%s)
				cwebp -mt -af -quiet "${s}" -o /tmp/"${s##.*\/}"_temp_"${ts}".webp #&>/dev/null
				if [[ -f /tmp/"${s##.*\/}"_temp_"${ts}".webp ]]; then
					size_new=$(stat -c%s /tmp/"${s##.*\/}"_temp_"${ts}".webp 2>/dev/null || echo "0")
					size_original=$(stat -c%s "${s}" 2>/dev/null || echo "0")
					if [[ -n ${size_original} && -n ${size_new} && ${size_original} -gt ${size_new} && ${size_new} -gt "0" ]]; then
						size_diff=$((size_original - size_new))
						echo "${s}: Saved ${size_diff} bytes"         #&> /dev/null
						mv /tmp/"${s##.*\/}"_temp_"${ts}".webp "${s}" #&> /dev/null
					else
						echo "${s}: Minimum size is ${size_original} bytes" #&> /dev/null
						rm /tmp/"${s##.*\/}"_temp_"${ts}".webp              #&> /dev/null
						keep_compressing_picture=0
					fi
				else
					keep_compressing_picture=0
				fi
			else
				keep_compressing_picture=0
			fi
		else
			keep_compressing_picture=0
		fi
	done
}
while read -r s; do
	s_webp_loop "${s}" & #&>/dev/null &
	if [[ $(jobs -r -p | wc -l) -ge $(getconf _NPROCESSORS_ONLN) ]]; then
		wait -n
	fi
done < <(find . -type f -iname "*.webp" \( -size +10k \))
wait

#avif
t_avif_loop() {
	keep_compressing_picture=1
	while [[ ${keep_compressing_picture} -gt 0 ]]; do
		if [[ -f ${t} ]]; then
			ts=$(date +%s)
			avifdec "${t}" /tmp/"${t##.*\/}"_temp_"${ts}".png && avifenc --codec aom -q 45 /tmp/"${t##.*\/}"_temp_"${ts}".png /tmp/"${t##.*\/}"_temp_"${ts}".avif
			if [[ -f /tmp/"${t##.*\/}"_temp_"${ts}".avif ]]; then
				size_new=$(stat -c%s /tmp/"${t##.*\/}"_temp_"${ts}".avif 2>/dev/null || echo "0")
				size_original=$(stat -c%s "${t}" 2>/dev/null || echo "0")
				if [[ -n ${size_original} && -n ${size_new} && ${size_original} -gt ${size_new} && ${size_new} -gt "0" ]]; then
					size_diff=$((size_original - size_new))
					echo "${t}: Saved ${size_diff} bytes"         #&> /dev/null
					mv /tmp/"${t##.*\/}"_temp_"${ts}".avif "${t}" #&> /dev/null
				else
					echo "${t}: Minimum size is ${size_original} bytes" #&> /dev/null
					rm /tmp/"${t##.*\/}"_temp_"${ts}".avif              #&> /dev/null
					keep_compressing_picture=0
				fi
			else
				keep_compressing_picture=0
			fi
			rm /tmp/"${p##.*\/}"_temp_"${ts}".png
		else
			keep_compressing_picture=0
		fi
	done
}
while read -r t; do
	t_avif_loop "${t}" & #&>/dev/null &
	if [[ $(jobs -r -p | wc -l) -ge $(getconf _NPROCESSORS_ONLN) ]]; then
		wait -n
	fi
done < <(find . -type f -iname "*.avif" \( -size +10k \))
wait

#Fix extensions
while read -r i; do
	if file -b "${i}" | grep -vq "PNG" | grep -vq "empty" | grep -vq "symbolic link" | grep -vq "directory" | grep -vq "text"; then
		if file -b "${i}" | grep -q "JPEG"; then
			mv "${i}" "${i%.*}".jpg
			#p="${i%.*}.jpg"
			#p_jpeg_loop "${p}"
			#jpegoptim -m76 "${i%.*}".jpg #&>/dev/null
		elif file -b "${i}" | grep -q "GIF"; then
			mv "${i}" "${i%.*}".gif
			#gifsicle --batch -O3 --lossy=80 --colors=255 "${i%.*}".gif #&>/dev/null
		elif file -b "${i}" | grep -q "Web/P"; then
			mv "${i}" "${i%.*}".webp
			#cwebp -mt -af -quiet $i
		elif file -b "${i}" | grep -q "AVIF"; then
			mv "${i}" "${i%.*}".avif
			#avifdec "${i}" /tmp/"${i##.*\/}"_temp.png && avifenc --codec aom -q 45 /tmp/"${i##.*\/}"_temp.png "${i}" && rm /tmp/"${i##.*\/}"_temp.png
		fi
	fi
done < <(find . -iname "*.png")
while read -r j; do
	if file -b "${j}" | grep -v -q -e "JPEG" -e "empty" -e "symbolic link" -e "directory" -e "text"; then
		if file -b "${j}" | grep -q "PNG"; then
			mv "${j}" "${j%.*}".png
			#oxipng -o max "${j%.*}".png #&>/dev/null
		elif file -b "${j}" | grep -q "GIF"; then
			mv "${j}" "${j%.*}".gif
			#gifsicle --batch -O3 --lossy=80 --colors=255 "${j%.*}".gif #&>/dev/null
		elif file -b "${j}" | grep -q "Web/P"; then
			mv "${j}" "${j%.*}".webp
			#cwebp -mt -af -quiet $i
		elif file -b "${j}" | grep -q "AVIF"; then
			mv "${j}" "${j%.*}".avif
			#avifdec "${j}" /tmp/"${i##.*\/}"_temp.png && avifenc --codec aom -q 45 /tmp/"${j##.*\/}"_temp.png "${j}" && rm /tmp/"${j##.*\/}"_temp.png
		fi
	fi
done < <(find . \( -iname "*.jpg" -or -iname "*.jpeg" \))
while read -r k; do
	if file -b "${k}" | grep -v -q -e "GIF" -e "empty" -e "symbolic link" -e "directory" -e "text"; then
		if file -b "${k}" | grep -q "JPEG"; then
			mv "${k}" "${k%.*}".jpg
			#jpegoptim -m76 "${k%.*}".jpg #&>/dev/null
		elif file -b "${k}" | grep -q "PNG"; then
			mv "${k}" "${k%.*}".png
			#oxipng -o max "${k%.*}".png #&>/dev/null
		elif file -b "${k}" | grep -q "Web/P"; then
			mv "${k}" "${k%.*}".webp
			#cwebp -mt -af -quiet $k
		elif file -b "${k}" | grep -q "AVIF"; then
			mv "${k}" "${k%.*}".avif
			#avifdec "${k}" /tmp/"${k##.*\/}"_temp.png && avifenc --codec aom -q 45 /tmp/"${k##.*\/}"_temp.png "${k}" && rm /tmp/"${k##.*\/}"_temp.png
		fi
	fi
done < <(find . -iname "*.gif")
while read -r l; do
	if file -b "${l}" | grep -v -q -e "Web/P" -e "empty" -e "symbolic link" -e "directory" -e "text"; then
		if file -b "${l}" | grep -q "JPEG"; then
			mv "${l}" "${l%.*}".jpg
			#jpegoptim -m76 "${l%.*}".jpg #&>/dev/null
		elif file -b "${l}" | grep -q "PNG"; then
			mv "${l}" "${l%.*}".png
			#oxipng -o max "${l%.*}".png #&>/dev/null
		elif file -b "${l}" | grep -q "Web/P"; then
			mv "${l}" "${l%.*}".webp
			#cwebp -mt -af -quiet $l
		elif file -b "${l}" | grep -q "AVIF"; then
			mv "${l}" "${l%.*}".avif
			#avifdec "${l}" /tmp/"${l##.*\/}"_temp.png && avifenc --codec aom -q 45 /tmp/"${l##.*\/}"_temp.png "${l}" && rm /tmp/"${l##.*\/}"_temp.png
		fi
	fi
done < <(find . -iname "*.webp")
while read -r m; do
	if file -b "${m}" | grep -v -q -e "Web/P" -e "empty" -e "symbolic link" -e "directory" -e "text"; then
		if file -b "${m}" | grep -q "JPEG"; then
			mv "${m}" "${m%.*}".jpg
			#jpegoptim -m76 "${m%.*}".jpg #&>/dev/null
		elif file -b "${m}" | grep -q "PNG"; then
			mv "${m}" "${m%.*}".png
			#oxipng -o max "${m%.*}".png #&>/dev/null
		elif file -b "${m}" | grep -q "GIF"; then
			mv "${m}" "${m%.*}".gif
			#gifsicle --batch -O3 --lossy=80 --colors=255 "${m%.*}".gif #&>/dev/null
		elif file -b "${m}" | grep -q "Web/P"; then
			mv "${m}" "${m}%.*}".webp
			#cwebp -mt -af -quiet $m
		fi
	fi
done < <(find . -iname "*.avif")
