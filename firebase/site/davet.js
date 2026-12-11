// Davet sayfası (D63): /i/<kod> adresindeki kodu "Arkada'da aç" bağlantısına koyar.
// Uygulama yüklüyse arkada://i/<kod> onu açar ve arkadaşlık isteği ekranı gelir.
const code = location.pathname.split('/').filter(Boolean)[1] || '';
if (/^[A-Za-z0-9]{10}$/.test(code)) {
  for (const a of document.querySelectorAll('a[data-invite]')) a.href = `arkada://i/${code}`;
}
