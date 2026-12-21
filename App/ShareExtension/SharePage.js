// Runs in the page when you share it from Safari: hands the extension the address and the page as
// it's displayed. It changes nothing and sends nothing.
var SharePage = function () {};
SharePage.prototype = {
  run: function (args) {
    args.completionFunction({
      url: document.URL,
      html: document.documentElement.outerHTML,
    });
  },
};
var ExtensionPreprocessingJS = new SharePage();
