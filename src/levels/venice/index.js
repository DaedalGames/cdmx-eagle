import { boatMotion, flight } from './motion.js'
import { lighting } from './lighting.js'
import { lightFields } from './fields.js'

const base = 'art/worlds/venice.'
const decoder = new TextDecoder('utf-8', { fatal:true })
const json = bytes => JSON.parse(decoder.decode(bytes))

// The original art packs are single gzip members. Keep just one decoded
// allocation, including for the 390 MB base district. read can return a view.
async function inflate(bytes, expected, signal, report) {
  const compressed = bytes[0] === 31 && bytes[1] === 139
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.length)
  const size = compressed ? view.getUint32(bytes.length-4, true) : bytes.length
  if (!size || (expected ? size !== expected.expanded : size > 262144)) throw Error('Wrong pack size')
  // The 13 irradiance layers have identical decoded lengths. Check their
  // member identity too, then let DecompressionStream verify the body.
  if (compressed && expected && view.getUint32(bytes.length-8,true) !== expected.crc)
    throw Error('Unexpected gzip member')
  if (!compressed) {
    return bytes.byteOffset === 0 && bytes.length === bytes.buffer.byteLength
      ? bytes.buffer : new Uint8Array(bytes).buffer
  }
  const output = new Uint8Array(size)
  let used = 0
  // Bound each write to the decoder. A Blob would copy up to 103 MB
  // of compressed input on top of the host's asset and the output array.
  let offset = 0
  const stream = new ReadableStream({
    pull(controller) {
      const end = Math.min(bytes.length, offset+65536)
      controller.enqueue(bytes.subarray(offset,end))
      offset = end
      if (end === bytes.length) controller.close()
    }
  }).pipeThrough(new DecompressionStream('gzip'), { signal })
  for await (const chunk of stream) {
    signal?.throwIfAborted()
    output.set(chunk, used)
    used += chunk.length
    report?.(used / size)
  }
  signal?.throwIfAborted()
  if (used !== size) throw Error('Incomplete gzip member')
  return output.buffer
}

export async function loadLevel({ read, signal, progress = () => {} }) {
  let assets
  async function asset(name) {
    signal?.throwIfAborted()
    if (assets && !Object.hasOwn(assets, name)) throw Error('Unknown Venice asset ' + name)
    const pending = read(name)
    let cancel, bytes
    try {
      if (!signal) bytes = await pending
      else {
        const aborted = new Promise((_,reject) => {
          cancel = () => reject(signal.reason)
          if (signal.aborted) cancel()
          else signal.addEventListener('abort', cancel, { once:true })
        })
        bytes = await Promise.race([pending, aborted])
      }
    } finally {
      if (cancel) signal.removeEventListener('abort', cancel)
    }
    signal?.throwIfAborted()
    if (!(bytes instanceof Uint8Array) || !bytes.length) throw Error('Missing Venice asset ' + name)
    const item = assets?.[name]
    if (item && bytes.length !== item.bytes && bytes.length !== item.expanded)
      throw Error('Incomplete Venice asset ' + name)
    return bytes
  }
  async function expand(name, report) {
    try {
      const item = assets[name]
      if (!Number.isSafeInteger(item?.expanded) || item.expanded < 1 || item.expanded > 512*1024*1024)
        throw Error('Unknown pack')
      return await inflate(await asset(name), item, signal, report)
    } catch (cause) {
      signal?.throwIfAborted()
      throw Error('Cannot load Venice pack ' + name, { cause })
    }
  }
  signal?.throwIfAborted()
  progress(0, 'Venice · Rialto and San Pantalon')
  const index = await asset(base + 'play15.gz')
  const data = json(await inflate(index, null, signal))
  assets = data.assets
  if (!assets || data.version !== 1 || data.starts?.length !== 48) throw Error('Invalid Play15 index')
  progress(.05, 'Venice · buildings and crossings')
  const plan = json(await expand(base + 'plan.gz'))
  if (plan.id !== 'venice' || plan.rio !== data.rio || plan.rialto !== data.rialto)
    throw Error('Venice collision plan does not match the canal meshes')
  // Precomputed with the edition's extendStarts(), including the room
  // approaches. Never re-run a different edition's launch logic on this plan.
  const { starts, tips, shortcuts, fishing, approaches } = data
  Object.assign(plan, { starts, tips, shortcuts, fishing })
  for (const [id, approach] of approaches) plan.rooms.find(r => r.id === id).approach = approach
  progress(.55, 'Venice · quays and streets')
  plan.walks = json(await expand(base + 'walk.gz'))
  plan.ways = json(await expand(base + 'ways.gz'))
  progress(.65, 'Venice · lagoon')
  const banks = new Uint8Array(await expand(base + 'bank.gz'))
  if (banks.length !== 2*6144*6144) throw Error('Incomplete Venice shoreline')
  function wetMargin(x,z) {
    const i = Math.floor(x + 3072), j = Math.floor(z + 3072)
    return i < 0 || i >= 6144 || j < 0 || j >= 6144 ? 14 : banks[2*(i+6144*j)]/17 - 1
  }
  // Gameplay keeps the game shutter and single fibre split. The optional
  // natural flight has separate lens, exposure, shutter and wingbeat keys.
  const tuning = { ...data.controls, shutter:.183, fibres:1, grade:4 }
  const motion = boatMotion(data.channels, data.berths)
  motion.flight = async () => flight(json(await expand(base + 'flight.gz')))
  const baked = { districts:data.districts, layers:data.layers, canals:[base+'rio', base+'rialto'] }
  const lights = { ...lighting(data.illumination), ...lightFields(baked.layers) }
  const settings = { year:1600, artName:'art/worlds/venice', flightRadius:3580, quality:1,
    // Match canal.js grid and the fourth-order term in water.wgsl together.
    waterGrid:{sectors:320,rings:227,outerScale:9183},
    mirrorScales:[.58,.89,1.125], venicePrint:true, lagoonEdition:true, venetianGlass:true,
    venetianPalette:true, tidalRiver:false, lowCanal:true }
  progress(1, 'Venice · city plan ready')
  signal?.throwIfAborted()
  return { id:'venice', plan, banks, wetMargin, spawn:starts[0], settings, tuning,
    film:data.film, lights, motion, baked, read:asset, expand, signal }
}
