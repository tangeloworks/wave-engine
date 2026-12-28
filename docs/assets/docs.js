(function () {
    "use strict";

    var root = document.documentElement;
    var content = document.getElementById("content");
    var sidebar = document.getElementById("sidebar");
    var toggle = document.getElementById("menu-toggle");
    var themeBtn = document.getElementById("theme-toggle");
    var searchBtn = document.getElementById("search-open");
    var backdrop = document.getElementById("search-modal");
    var input = document.getElementById("search");
    var closeBtn = document.getElementById("search-close");
    var results = document.getElementById("results");
    var pageToc = document.getElementById("on-this-page");

    function each(selector, scope, fn) {
        if (!scope) return;
        Array.prototype.forEach.call(scope.querySelectorAll(selector), fn);
    }

    function escapeHtml(text) {
        return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
    }

    // Theme: always default to light mode; allow optional manual toggle.
    function applyTheme(mode) {
        var dark = mode === "dark";
        if (dark) root.setAttribute("data-theme", "dark");
        else root.removeAttribute("data-theme");
        if (themeBtn) {
            themeBtn.textContent = dark ? "Light" : "Dark";
            themeBtn.setAttribute("aria-label", dark ? "Switch to light mode" : "Switch to dark mode");
        }
    }

    var savedTheme = null;
    try { savedTheme = localStorage.getItem("wave-docs-theme"); } catch (_) {}
    applyTheme(savedTheme === "dark" ? "dark" : "light");

    if (themeBtn) {
        themeBtn.addEventListener("click", function () {
            var next = root.getAttribute("data-theme") === "dark" ? "light" : "dark";
            applyTheme(next);
            try { localStorage.setItem("wave-docs-theme", next); } catch (_) {}
        });
    }

    // Build right-hand "On this page" TOC from h2 and h3 elements.
    if (pageToc) {
        var tocHtml = "";
        each("h2[id], h3[id]", content, function (heading) {
            var cls = heading.tagName === "H3" ? ' class="toc-h3"' : "";
            tocHtml += '<li><a href="#' + heading.id + '"' + cls + ">" + escapeHtml(heading.textContent) + "</a></li>";
        });
        pageToc.innerHTML = tocHtml;
    }

    // Build search index before injecting Copy buttons into <pre> blocks.
    var entries = [];
    var chapter = "Overview";
    each("h1[id], h2[id], h3[id], p, li, pre, tr", content, function (node) {
        if (/^H[123]$/.test(node.tagName)) {
            if (node.tagName !== "H3") chapter = node.textContent;
            entries.push({ id: node.id, title: node.textContent, chapter: chapter, text: "" });
        } else if (entries.length) {
            var text = node.tagName === "TR"
                ? Array.prototype.map.call(node.cells, function (cell) { return cell.textContent; }).join(" ")
                : node.textContent;
            entries[entries.length - 1].text += text.replace(/\s+/g, " ") + " ";
        }
    });

    function search(query) {
        var words = query.toLowerCase().split(/\s+/).filter(Boolean);
        var found = [];
        entries.forEach(function (entry, order) {
            var title = entry.title.toLowerCase();
            var body = entry.text.toLowerCase();
            var score = 0;
            var all = words.every(function (word) {
                var inTitle = title.indexOf(word) !== -1;
                var hits = Math.min(body.split(word).length - 1, 5);
                score += (inTitle ? 24 : 0) + (title.indexOf(word) === 0 ? 6 : 0) + hits;
                return inTitle || hits > 0;
            });
            if (all) found.push({ entry: entry, score: score, order: order });
        });
        found.sort(function (a, b) { return b.score - a.score || a.order - b.order; });
        return { words: words, list: found.slice(0, 14) };
    }

    function highlight(text, words) {
        if (!words.length) return escapeHtml(text);
        var pattern = words.map(function (word) {
            return word.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
        }).join("|");
        return text.split(new RegExp("(" + pattern + ")", "i")).map(function (part, index) {
            return index % 2 ? "<mark>" + escapeHtml(part) + "</mark>" : escapeHtml(part);
        }).join("");
    }

    function snippet(text, words) {
        var at = words.length ? text.toLowerCase().indexOf(words[0]) : 0;
        var start = Math.max(0, at - 40);
        var piece = text.slice(start, start + 120).trim();
        return (start ? "…" : "") + piece + (start + 120 < text.length ? "…" : "");
    }

    var selected = -1;

    function select(index) {
        var links = results.querySelectorAll("a");
        if (!links.length) return;
        selected = (index + links.length) % links.length;
        each("a", results, function (link) { link.removeAttribute("aria-selected"); });
        links[selected].setAttribute("aria-selected", "true");
        links[selected].scrollIntoView({ block: "nearest" });
    }

    function renderResults() {
        var query = input.value.trim();
        if (!query) {
            var quick = entries.filter(function (e) {
                return ["quickstart", "first-project", "elements", "markup", "rbx", "switch", "api"].indexOf(e.id) !== -1;
            });
            results.innerHTML = quick.map(function (entry) {
                return '<li><a href="#' + entry.id + '"><span class="res-top"><b>' + escapeHtml(entry.title) + '</b><span class="res-cat">' + escapeHtml(entry.chapter) + '</span></span><small>' + escapeHtml(snippet(entry.text, [])) + "</small></a></li>";
            }).join("");
            selected = -1;
            select(0);
            return;
        }
        var found = search(query);
        results.innerHTML = found.list.map(function (item) {
            var entry = item.entry;
            return '<li><a href="#' + entry.id + '"><span class="res-top"><b>' + highlight(entry.title, found.words) + '</b><span class="res-cat">' + escapeHtml(entry.chapter) + '</span></span><small>' + highlight(snippet(entry.text, found.words), found.words) + "</small></a></li>";
        }).join("") || '<li class="none">No matches for "' + escapeHtml(query) + '"</li>';
        selected = -1;
        select(0);
    }

    function openSearch() {
        if (!backdrop) return;
        backdrop.hidden = false;
        input.value = "";
        renderResults();
        input.focus();
    }

    function closeSearch() {
        if (!backdrop) return;
        backdrop.hidden = true;
    }

    function setMenu(open) {
        document.body.classList.toggle("nav-open", open);
        if (toggle) toggle.setAttribute("aria-expanded", String(open));
    }

    if (searchBtn) searchBtn.addEventListener("click", openSearch);
    if (closeBtn) closeBtn.addEventListener("click", closeSearch);
    if (backdrop) {
        backdrop.addEventListener("click", function (event) {
            if (event.target === backdrop) closeSearch();
        });
    }
    if (input) {
        input.addEventListener("input", renderResults);
        input.addEventListener("keydown", function (event) {
            if (event.key === "ArrowDown" || event.key === "ArrowUp") {
                event.preventDefault();
                select(selected + (event.key === "ArrowDown" ? 1 : -1));
            } else if (event.key === "Enter") {
                var links = results.querySelectorAll("a");
                if (links[selected]) {
                    links[selected].click();
                    closeSearch();
                }
            }
        });
    }
    if (results) {
        results.addEventListener("click", function (event) {
            if (event.target.closest("a")) closeSearch();
        });
    }

    if (sidebar) {
        sidebar.addEventListener("click", function (event) {
            if (event.target.closest("a")) setMenu(false);
        });
    }
    if (toggle) {
        toggle.addEventListener("click", function () {
            setMenu(!document.body.classList.contains("nav-open"));
        });
    }
    document.addEventListener("click", function (event) {
        if (sidebar && toggle && !sidebar.contains(event.target) && !toggle.contains(event.target)) setMenu(false);
    });

    document.addEventListener("keydown", function (event) {
        var typing = /^(INPUT|TEXTAREA|SELECT)$/.test(document.activeElement.tagName);
        if ((event.key === "/" && !typing) || (event.key.toLowerCase() === "k" && (event.ctrlKey || event.metaKey))) {
            event.preventDefault();
            openSearch();
        } else if (event.key === "Escape") {
            closeSearch();
            setMenu(false);
        }
    });

    // Scroll spy for left sidebar and right "On this page" TOC.
    var headings = content.querySelectorAll("h1[id], h2[id], h3[id]");
    var leftLinks = {};
    var rightLinks = {};
    each("a[href^='#']", sidebar, function (link) { leftLinks[link.getAttribute("href").slice(1)] = link; });
    each("a[href^='#']", pageToc, function (link) { rightLinks[link.getAttribute("href").slice(1)] = link; });

    var currentLeft = null;
    var currentRight = null;
    var queued = false;

    function track() {
        queued = false;
        var activeLeft = "overview";
        var activeRight = null;
        for (var i = 0; i < headings.length; i++) {
            if (headings[i].getBoundingClientRect().top > 110) break;
            if (leftLinks[headings[i].id]) activeLeft = headings[i].id;
            if (rightLinks[headings[i].id]) activeRight = headings[i].id;
        }
        if (window.innerHeight + window.pageYOffset >= root.scrollHeight - 4) {
            activeLeft = "api";
            activeRight = "api-rbx";
        }
        if (activeLeft !== currentLeft) {
            if (leftLinks[currentLeft]) leftLinks[currentLeft].removeAttribute("aria-current");
            currentLeft = activeLeft;
            if (leftLinks[currentLeft]) {
                leftLinks[currentLeft].setAttribute("aria-current", "location");
                var group = leftLinks[currentLeft].closest("details");
                if (group) group.open = true;
            }
        }
        if (activeRight !== currentRight) {
            if (rightLinks[currentRight]) rightLinks[currentRight].removeAttribute("aria-current");
            currentRight = activeRight;
            if (rightLinks[currentRight]) rightLinks[currentRight].setAttribute("aria-current", "location");
        }
    }

    window.addEventListener("scroll", function () {
        if (!queued) { queued = true; window.requestAnimationFrame(track); }
    }, { passive: true });
    track();

    // Lua and shell syntax highlighting + Copy button.
    var LUA = /(--\[\[[\s\S]*?\]\]|--[^\n]*)|("(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*')|\b(and|break|do|else|elseif|end|false|for|function|if|in|local|nil|not|or|repeat|return|then|true|until|while)\b|\b(\d+(?:\.\d+)?)\b/g;
    var SHELL = /((?:^|[ \t])#[^\n]*)|('[^'\n]*'|"[^"\n]*")/gm;

    function paint(source, pattern) {
        var html = "";
        var last = 0;
        source.replace(pattern, function (match) {
            var groups = Array.prototype.slice.call(arguments, 1, -2);
            var offset = arguments[arguments.length - 2];
            var kind = ["c", "s", "k", "n"][groups.findIndex(function (group) { return group !== undefined; })];
            html += escapeHtml(source.slice(last, offset)) + '<span class="tok-' + kind + '">' + escapeHtml(match) + "</span>";
            last = offset + match.length;
            return match;
        });
        return html + escapeHtml(source.slice(last));
    }

    function copyText(text) {
        if (navigator.clipboard && window.isSecureContext) return navigator.clipboard.writeText(text);
        var area = document.createElement("textarea");
        area.value = text;
        document.body.appendChild(area);
        area.select();
        var copied = document.execCommand("copy");
        area.remove();
        return copied ? Promise.resolve() : Promise.reject(new Error("copy failed"));
    }

    each("pre", content, function (pre) {
        var code = pre.querySelector("code");
        if (!code) return;
        var source = code.textContent;
        if (code.className === "language-lua") code.innerHTML = paint(source, LUA);
        else if (/language-(sh|powershell)/.test(code.className)) code.innerHTML = paint(source, SHELL);
        if (code.className === "language-text") return;

        var button = document.createElement("button");
        button.type = "button";
        button.className = "copy";
        button.textContent = "Copy";
        button.addEventListener("click", function () {
            copyText(source).then(function () { return "Copied"; }, function () { return "Ctrl+C"; })
                .then(function (label) {
                    button.textContent = label;
                    setTimeout(function () { button.textContent = "Copy"; }, 1500);
                });
        });
        pre.appendChild(button);
    });
})();
