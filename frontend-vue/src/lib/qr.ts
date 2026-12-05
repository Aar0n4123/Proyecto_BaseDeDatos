// Generador de códigos QR (modo byte, corrección M, versiones 1 a 4) · Autoría: Nadibeth Buiz
// Escrito sin librerías externas para que la app no dependa de servicios de terceros.
// Devuelve una matriz de booleanos (true = módulo oscuro) que el componente dibuja en SVG.

const EC_M: Record<number, { datos: number; bloques: number; ec: number }> = {
  1: { datos: 16, bloques: 1, ec: 10 },
  2: { datos: 28, bloques: 1, ec: 16 },
  3: { datos: 44, bloques: 1, ec: 26 },
  4: { datos: 64, bloques: 2, ec: 18 },
}
const ALINEACION: Record<number, number[]> = { 1: [], 2: [6, 18], 3: [6, 22], 4: [6, 26] }

// Aritmética en GF(256) con el polinomio primitivo 0x11D
const EXP = new Array<number>(512)
const LOG = new Array<number>(256)
;(() => {
  let x = 1
  for (let i = 0; i < 255; i++) {
    EXP[i] = x
    LOG[x] = i
    x <<= 1
    if (x & 0x100) x ^= 0x11d
  }
  for (let i = 255; i < 512; i++) EXP[i] = EXP[i - 255]!
})()
const mul = (a: number, b: number) => (a === 0 || b === 0 ? 0 : EXP[LOG[a]! + LOG[b]!]!)

function generador(grado: number): number[] {
  let g = [1]
  for (let i = 0; i < grado; i++) {
    const n = new Array<number>(g.length + 1).fill(0)
    for (let j = 0; j < g.length; j++) {
      n[j] = n[j]! ^ g[j]!
      n[j + 1] = n[j + 1]! ^ mul(g[j]!, EXP[i]!)
    }
    g = n
  }
  return g
}

function reedSolomon(datos: number[], grado: number): number[] {
  const g = generador(grado)
  const r = [...datos, ...new Array<number>(grado).fill(0)]
  for (let i = 0; i < datos.length; i++) {
    const c = r[i]!
    if (c !== 0) for (let j = 0; j < g.length; j++) r[i + j] = r[i + j]! ^ mul(g[j]!, c)
  }
  return r.slice(datos.length)
}

export function generarQR(texto: string): boolean[][] {
  const bytes = Array.from(new TextEncoder().encode(texto))
  const version = [1, 2, 3, 4].find((v) => bytes.length + 2 <= EC_M[v]!.datos)
  if (!version) throw new Error('Texto demasiado largo para el QR')
  const { datos: capacidad, bloques, ec } = EC_M[version]!

  // 1. Flujo de bits: modo byte (0100), longitud (8 bits), datos, terminador y relleno
  const bits: number[] = []
  const poner = (valor: number, n: number) => { for (let i = n - 1; i >= 0; i--) bits.push((valor >>> i) & 1) }
  poner(0b0100, 4)
  poner(bytes.length, 8)
  bytes.forEach((b) => poner(b, 8))
  poner(0, Math.min(4, capacidad * 8 - bits.length))
  while (bits.length % 8) bits.push(0)
  const cw: number[] = []
  for (let i = 0; i < bits.length; i += 8) cw.push(parseInt(bits.slice(i, i + 8).join(''), 2))
  for (let p = 0; cw.length < capacidad; p++) cw.push(p % 2 ? 0x11 : 0xec)

  // 2. Bloques con su corrección de errores, intercalados
  const tam = capacidad / bloques
  const bd: number[][] = [], be: number[][] = []
  for (let b = 0; b < bloques; b++) {
    const d = cw.slice(b * tam, (b + 1) * tam)
    bd.push(d)
    be.push(reedSolomon(d, ec))
  }
  const final: number[] = []
  for (let i = 0; i < tam; i++) bd.forEach((d) => final.push(d[i]!))
  for (let i = 0; i < ec; i++) be.forEach((e) => final.push(e[i]!))

  // 3. Matriz con los patrones fijos
  const n = 17 + 4 * version
  const m: (boolean | null)[][] = Array.from({ length: n }, () => new Array<boolean | null>(n).fill(null))
  const fijo: boolean[][] = Array.from({ length: n }, () => new Array<boolean>(n).fill(false))
  const set = (f: number, c: number, v: boolean) => { m[f]![c] = v; fijo[f]![c] = true }
  const buscador = (f0: number, c0: number) => {
    for (let f = -1; f <= 7; f++) for (let c = -1; c <= 7; c++) {
      const ff = f0 + f, cc = c0 + c
      if (ff < 0 || cc < 0 || ff >= n || cc >= n) continue
      const borde = f === -1 || f === 7 || c === -1 || c === 7
      const anillo = f === 0 || f === 6 || c === 0 || c === 6
      const centro = f >= 2 && f <= 4 && c >= 2 && c <= 4
      set(ff, cc, !borde && (anillo || centro))
    }
  }
  buscador(0, 0); buscador(0, n - 7); buscador(n - 7, 0)
  for (let i = 8; i < n - 8; i++) { set(6, i, i % 2 === 0); set(i, 6, i % 2 === 0) }
  const al = ALINEACION[version]!
  for (const f of al) for (const c of al) {
    if (fijo[f]![c]) continue
    for (let a = -2; a <= 2; a++) for (let b = -2; b <= 2; b++) set(f + a, c + b, Math.max(Math.abs(a), Math.abs(b)) !== 1)
  }
  set(n - 8, 8, true) // módulo oscuro
  // reservar las zonas de formato
  for (let i = 0; i < 9; i++) { if (!fijo[8]![i]) set(8, i, false); if (!fijo[i]![8]) set(i, 8, false) }
  for (let i = 0; i < 8; i++) { set(8, n - 1 - i, false); set(n - 1 - i, 8, false) }

  // 4. Colocación en zigzag desde la esquina inferior derecha
  const flujo: number[] = []
  final.forEach((b) => { for (let i = 7; i >= 0; i--) flujo.push((b >>> i) & 1) })
  let k = 0
  for (let col = n - 1, arriba = true; col > 0; col -= 2, arriba = !arriba) {
    if (col === 6) col--
    for (let i = 0; i < n; i++) {
      const f = arriba ? n - 1 - i : i
      for (const c of [col, col - 1]) {
        if (fijo[f]![c]) continue
        m[f]![c] = k < flujo.length ? flujo[k] === 1 : false
        k++
      }
    }
  }

  // 5. Máscara: se prueban las 8 y se elige la de menor penalización
  const mascaras = [
    (f: number, c: number) => (f + c) % 2 === 0, (f: number) => f % 2 === 0, (_f: number, c: number) => c % 3 === 0,
    (f: number, c: number) => (f + c) % 3 === 0, (f: number, c: number) => (Math.floor(f / 2) + Math.floor(c / 3)) % 2 === 0,
    (f: number, c: number) => ((f * c) % 2) + ((f * c) % 3) === 0, (f: number, c: number) => (((f * c) % 2) + ((f * c) % 3)) % 2 === 0,
    (f: number, c: number) => (((f + c) % 2) + ((f * c) % 3)) % 2 === 0,
  ]
  const conFormato = (mk: number): boolean[][] => {
    const r = m.map((fila, f) => fila.map((v, c) => (fijo[f]![c] ? !!v : !!v !== mascaras[mk]!(f, c))))
    let fmt = (0b00 << 3) | mk // corrección M = 00
    let resto = fmt << 10
    for (let i = 14; i >= 10; i--) if ((resto >>> i) & 1) resto ^= 0x537 << (i - 10)
    fmt = ((fmt << 10) | resto) ^ 0x5412
    const bit = (i: number) => ((fmt >>> i) & 1) === 1
    for (let i = 0; i <= 5; i++) r[i]![8] = bit(i)
    r[7]![8] = bit(6); r[8]![8] = bit(7); r[8]![7] = bit(8)
    for (let i = 9; i < 15; i++) r[8]![14 - i] = bit(i)
    for (let i = 0; i < 8; i++) r[8]![n - 1 - i] = bit(i)
    for (let i = 8; i < 15; i++) r[n - 15 + i]![8] = bit(i)
    r[n - 8]![8] = true
    return r
  }
  const penalizacion = (r: boolean[][]) => {
    let p = 0
    for (let f = 0; f < n; f++) for (const eje of [0, 1]) {
      let corrida = 1
      for (let c = 1; c < n; c++) {
        const a = eje ? r[c]![f] : r[f]![c], b = eje ? r[c - 1]![f] : r[f]![c - 1]
        if (a === b) { corrida++; if (corrida === 5) p += 3; else if (corrida > 5) p++ } else corrida = 1
      }
    }
    for (let f = 0; f < n - 1; f++) for (let c = 0; c < n - 1; c++) {
      const v = r[f]![c]
      if (v === r[f]![c + 1] && v === r[f + 1]![c] && v === r[f + 1]![c + 1]) p += 3
    }
    const oscuros = r.flat().filter(Boolean).length
    p += Math.floor(Math.abs((oscuros * 100) / (n * n) - 50) / 5) * 10
    return p
  }
  let mejor = conFormato(0), pMejor = penalizacion(mejor)
  for (let mk = 1; mk < 8; mk++) {
    const r = conFormato(mk), p = penalizacion(r)
    if (p < pMejor) { mejor = r; pMejor = p }
  }
  return mejor
}
