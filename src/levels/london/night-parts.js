// Which parts of the close work the address asks for. This sits apart from
// lamplight.js because the lamp register itself needs the answer.
//   ?station=1                     every part
//   ?station=1&lamplight=off       Billpress
//   ?station=1&lamplight=paving    only the parts named, comma separated
//   ?station=1&lean=streaks,rain   the parts named in a cheaper setting
//   ?station=1&lean=all            all of them in a cheaper setting
export const lamplightParts=['paving','masonry','lanterns','rooms','shops','streaks','rain','river','halo']
// Saving the private page loses its query string. A standalone London
// survey opened directly (or with the file host's path alone) still
// starts on the Christmas track with the same lens and lamp circuits.
// Explicit routes and all instrumented views retain their own settings.
export function flightSearch(search=globalThis.location?.search||''){
  const params=new URLSearchParams(search)
  if(!params.has('place'))params.set('station','1')
  return '?'+params
}
export function lamplight(search=flightSearch()){
  const query=new URLSearchParams(search)
  const flight=query.has('station')&&!query.has('place')
  const named=query.get('lamplight')
  const keep=named===null||named==='on'?lamplightParts:named.split(',')
  return lamplightParts.filter(part=>flight&&keep.includes(part))
}
export function leanParts(search=flightSearch()){
  const named=new URLSearchParams(search).get('lean')
  if(!named)return []
  return lamplight(search).filter(part=>named==='all'||named.split(',').includes(part))
}
export function photographicLens(wanted=lamplight(),lean=leanParts()){
  return wanted.includes('halo')&&!lean.includes('halo')
}
