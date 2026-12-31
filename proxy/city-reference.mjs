// BPS kabupaten/kota codes. Only explicit province and city pairs are mapped.
// RajaOngkir domestic-destination IDs are lookup keys, never BPS codes.
// Source and update rules: supabase/verification/marketing_events_local.md.
const codes = new Map();
function add(province, kind, name, code, uniqueName = false) {
  codes.set(province + '|' + kind + ' ' + name, code);
  if (uniqueName) codes.set(province + '|' + name, code);
}
for (const [name, code] of Object.entries({
  SELATAN: '3171', TIMUR: '3172', PUSAT: '3173', BARAT: '3174', UTARA: '3175',
})) add('DKI JAKARTA', 'KOTA', 'JAKARTA ' + name, code, true);
add('DKI JAKARTA','KABUPATEN','KEPULAUAN SERIBU','3101',true);
for (const [province, name, city, regency] of [
  ['JAWA BARAT','BOGOR','3271','3201'],
  ['JAWA BARAT','SUKABUMI','3272','3202'],
  ['JAWA BARAT','BANDUNG','3273','3204'],
  ['JAWA BARAT','CIREBON','3274','3209'],
  ['JAWA BARAT','BEKASI','3275','3216'],
  ['JAWA BARAT','TASIKMALAYA','3278','3206'],
  ['JAWA TENGAH','SEMARANG','3374','3322'],
  ['JAWA TIMUR','MALANG','3573','3507'],
  ['BANTEN','TANGERANG','3671','3603'],
  ['BANTEN','SERANG','3673','3604'],
]) {
  add(province,'KOTA',name,city);
  add(province,'KABUPATEN',name,regency);
}
add('JAWA BARAT','KOTA','DEPOK','3276',true);
add('JAWA BARAT','KOTA','CIMAHI','3277',true);
add('JAWA BARAT','KABUPATEN','BANDUNG BARAT','3217',true);
add('JAWA TENGAH','KOTA','SURAKARTA','3372',true);
add('DI YOGYAKARTA','KOTA','YOGYAKARTA','3471',true);
add('JAWA TIMUR','KOTA','SURABAYA','3578',true);
add('JAWA TIMUR','KABUPATEN','SIDOARJO','3515',true);
add('BANTEN','KOTA','TANGERANG SELATAN','3674',true);
add('BANTEN','KOTA','CILEGON','3672',true);

const normalized = text => typeof text === 'string' && text.length <= 80
  ? text.toUpperCase().trim().replace(/\s+/g,' ') : '';

export function cityReferences(payload) {
  if (!Array.isArray(payload?.data) || payload.data.length > 1000 ||
      (payload.meta?.code != null && ![200,'200'].includes(payload.meta.code))) return [];
  const refs = [];
  for (const row of payload.data) {
    const id = row?.id;
    if (!['number','string'].includes(typeof id) ||
        !/^[1-9]\d{0,9}$/.test(String(id)) || Number(id)>2147483647) continue;
    const province = normalized(row.province_name)
      .replace(/^D\.I\. YOGYAKARTA$|^DAERAH ISTIMEWA YOGYAKARTA$/, 'DI YOGYAKARTA');
    const city = normalized(row.city_name)
      .replace(/^KAB\.? /,'KABUPATEN ')
      .replace(/^KOTA ADMINISTRASI /,'KOTA ')
      .replace(/^(.+) (?:\(KOTA\)|KOTA)$/,'KOTA $1')
      .replace(/^(.+) (?:\(KABUPATEN\)|KABUPATEN)$/,'KABUPATEN $1');
    const code = codes.get(province+'|'+city);
    if (code) refs.push([Number(id),code]);
  }
  return refs;
}
