// Read groups of compressed pages without expanding several full atlases
// at once. An 8192 by 8192 RGBA layer alone occupies 256 MiB. Close each
// bitmap immediately after issuing its copies, including a failed upload.
export async function canalImages(level,count,name,upload) {
  for(let first=0;first<count;first+=4) {
    level.signal?.throwIfAborted()
    const n=Math.min(4,count-first)
    const batch=await Promise.all(Array.from({length:n},(_,j)=>level.read(name(first+j))))
    for(let j=0;j<n;j++){
      level.signal?.throwIfAborted()
      const image=await createImageBitmap(new Blob([batch[j]],{type:'image/webp'}))
      try{
        level.signal?.throwIfAborted()
        upload(image,first+j)
      }finally{image.close()}
    }
  }
}
