// Render every ```mermaid code block with Mermaid.
//
// Mermaid's bundle is a UMD build and its fastdom part registers with an AMD
// define() when one exists. Documenter loads RequireJS, so window.define is a
// function and the bundle throws while loading. Fetch the bundle, run it once
// with define hidden, then restore define. The `pre > code.language-mermaid`
// block is turned into a plain div first, so the code styling does not apply
// to the rendered SVG.
(function () {
  var MERMAID_URL = "https://cdn.jsdelivr.net/npm/mermaid@11.17.2/dist/mermaid.min.js";

  function render() {
    if (typeof mermaid === "undefined") return;
    document.querySelectorAll("pre > code.language-mermaid").forEach(function (code) {
      var div = document.createElement("div");
      div.className = "mermaid";
      div.textContent = code.textContent;
      code.parentNode.replaceWith(div);
    });
    mermaid.initialize({ startOnLoad: false, securityLevel: "loose" });
    mermaid.run({ querySelector: ".mermaid" });
  }

  function load() {
    // Only pages that hold a diagram pay for the bundle.
    if (!document.querySelector("pre > code.language-mermaid")) return;
    fetch(MERMAID_URL)
      .then(function (r) { return r.text(); })
      .then(function (src) {
        var saved = window.define;
        window.define = undefined;
        try {
          var s = document.createElement("script");
          s.textContent = src;
          document.head.appendChild(s);
        } finally {
          window.define = saved;
        }
        render();
      })
      .catch(function () {});
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", load);
  } else {
    load();
  }
})();
