// Live sky energy and the two fixed Cycles light directions are distinct.
// Return arguments for the native sunClip projection in world metres.
export function lighting({ sun, bank, rio, rialto }) {
  function district(eye, ahead) {
    const d = 11 + Math.min(100, Math.max(0,eye.y-12)*1.12)
    const centre = [eye.x+ahead.x*d, Math.max(16,eye.y*.19), eye.z+ahead.z*d]
    return [centre,113,500,3072,sun]
  }
  function movingCast(eye, ahead) {
    const bridge = Math.hypot(eye.x-4.445, eye.z+13.245) < 222
    if (!bridge && Math.hypot(eye.x+914.927, eye.z-254.785) > 222) return null
    const centre = [eye.x+ahead.x*10,Math.max(6,eye.y+ahead.y*10),eye.z+ahead.z*10]
    return [centre,15.4,64,1536,bridge ? rialto : rio]
  }
  return { sun, bank, rio, rialto, district, movingCast }
}
