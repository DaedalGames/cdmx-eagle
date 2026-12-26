// Resource ownership follows the loaded city. Programs and bind groups can be
// collected normally. Buffers, images and timers are released explicitly at a
// switch, even if a texture stream finishes after its city has been cancelled.
export function residency(device) {
  const assets = new Set(), methods = new Map()
  let closed = false
  const allocate = new Set(['createBuffer','createTexture','createQuerySet'])
  const view = new Proxy(device, {
    get(target, name) {
      if (methods.has(name)) return methods.get(name)
      const value = target[name]
      if (typeof value !== 'function') return value
      const method = allocate.has(name) ? descriptor => {
        if (closed) throw new DOMException('City left', 'AbortError')
        const item = value.call(target, descriptor)
        assets.add(item)
        return item
      } : value.bind(target)
      methods.set(name, method)
      return method
    }
  })
  return {
    device: view,
    get size() { return assets.size },
    release() {
      closed = true
      for (const item of assets) item.destroy()
      assets.clear()
    }
  }
}

// The old frame callback must stop before a new level can touch the device.
// Serialize teardown, not requests. A superseded load can never resume a tick.
export function flightSession({load, close, failure, request = f => requestAnimationFrame(f), cancel = id => globalThis.cancelAnimationFrame?.(id)}) {
  let active = null, pending = null, serial = Promise.resolve()
  const select = id => {
    if (pending?.id === id) return pending.done
    if (!pending && active?.id === id && active.result && !active.errors?.length && !active.signal.aborted) {
      return Promise.resolve(active.result)
    }
    pending?.abort()
    active?.abort()
    const owner = new AbortController()
    const {signal} = owner
    let frame
    const next = {id,signal,abort() {
      if (signal.aborted) return
      owner.abort()
      if (frame != null) cancel(frame)
    }}
    pending = next
    async function switchCity() {
      if (signal.aborted) return
      if (active) {
        const previous = active
        active = null
        await close(previous)
        if (signal.aborted) return
      }
      active = next
      if (!id) return
      try {
        const result = await load(next)
        next.result = result
        if (signal.aborted) return
        if (result?.tick) {
          const tick = time => {
            if (signal.aborted) return
            try { result.tick(time) }
            catch (error) { failure(error, next); return }
            if (!signal.aborted) frame = request(tick)
          }
          frame = request(tick)
        }
        return result
      } catch (error) {
        if (!signal.aborted) failure(error, next)
      }
    }
    next.done = serial.then(switchCity).finally(() => {
      if (pending === next) pending = null
    })
    serial = next.done.catch(error => failure(error, next))
    return next.done
  }
  return {select, get current() { return active }, get waiting() { return pending?.id }}
}
