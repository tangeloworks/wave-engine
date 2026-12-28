(function () {
    "use strict";

    var root = document.documentElement;
    var content = document.getElementById("content");
    var sidebar = document.getElementById("sidebar");
    var input = document.getElementById("search");
    var results = document.getElementById("results");
    var toggle = document.getElementById("menu-toggle");

    function each(selector, scope, fn) {
        Array.prototype.forEach.call(scope.querySelectorAll(selector), fn);
    }

    function escapeHtml(text) {
        return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
    }

    // Search index: one entry per heading, holding the text that follows it.
    // Built before code blocks gain buttons so their labels are not indexed.
    var entries = [];
    var chapter = "";
    each("h1, h2, h3, p, li, pre, tr", content, function (node) {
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
                score += (inTitle ? 20 : 0) + (title.indexOf(word) === 0 ? 5 : 0) + hits;
                return inTitle || hits > 0;
            });
            if (all) found.push({ entry: entry, score: score, order: order });
        });
        found.sort(function (a, b) { return b.score - a.score || a.order - b.order; });
        return { words: words, list: found.slice(0, 12) };
    }

    function highlight(text, words) {
        var pattern = words.map(function (word) {
            return word.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
        }).join("|");
        return text.split(new RegExp("(" + pattern + ")", "i")).map(function (part, index) {
            return index % 2 ? "<mark>" + escapeHtml(part) + "</mark>" : escapeHtml(part);
        }).join("");
    }

    function snippet(text, words) {
        var at = text.toLowerCase().indexOf(words[0]);
        var start = Math.max(0, at - 35);
        var piece = text.slice(start, start + 100).trim();
        return (start ? "…" : "") + piece + (start + 100 < text.length ? "…" : "");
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

    function render() {
        var query = input.value.trim();
        sidebar.classList.toggle("searching", query !== "");
        results.hidden = query === "";
        if (!query) { results.innerHTML = ""; return; }
        var found = search(query);
        results.innerHTML = found.list.map(function (item) {
            var entry = item.entry;
            return '<li><a href="#' + entry.id + '"><b>' + highlight(entry.title, found.words) + "</b>"
                + (entry.chapter !== entry.title ? "<span>" + escapeHtml(entry.chapter) + "</span>" : "")
                + "<small>" + highlight(snippet(entry.text, found.words), found.words) + "</small></a></li>";
        }).join("") || '<li class="none">No results</li>';
        selected = -1;
        select(0);
    }

    function setMenu(open) {
        document.body.classList.toggle("nav-open", open);
        toggle.setAttribute("aria-expanded", String(open));
    }

    function clearSearch() {
        input.value = "";
        render();
    }

    input.addEventListener("input", render);
    input.addEventListener("keydown", function (event) {
        if (event.key === "ArrowDown" || event.key === "ArrowUp") {
            event.preventDefault();
            select(selected + (event.key === "ArrowDown" ? 1 : -1));
        } else if (event.key === "Enter") {
            var links = results.querySelectorAll("a");
            if (links[selected]) links[selected].click();
        }
    });

    sidebar.addEventListener("click", function (event) {
        var link = event.target.closest("a");
        if (!link) return;
        if (results.contains(link)) {
            clearSearch();
            input.blur();
        }
        setMenu(false);
    });

    toggle.addEventListener("click", function () {
        setMenu(!document.body.classList.contains("nav-open"));
    });

    document.addEventListener("click", function (event) {
        if (!sidebar.contains(event.target) && !toggle.contains(event.target)) setMenu(false);
    });

    document.addEventListener("keydown", function (event) {
        var typing = /^(INPUT|TEXTAREA|SELECT)$/.test(document.activeElement.tagName);
        if ((event.key === "/" && !typing) || (event.key.toLowerCase() === "k" && (event.ctrlKey || event.metaKey))) {
            event.preventDefault();
            setMenu(true);
            input.focus();
        } else if (event.key === "Escape") {
            clearSearch();
            setMenu(false);
        }
    });

    // mark the sidebar link for the section being read
    var headings = content.querySelectorAll("h1[id], h2[id], h3[id]");
    var links = {};
    each(".toc a", sidebar, function (link) { links[link.getAttribute("href").slice(1)] = link; });
    var current;
    var queued = false;

    function track() {
        queued = false;
        var active = "overview";
        // headings without a sidebar link keep the previous one marked
        for (var i = 0; i < headings.length; i++) {
            if (headings[i].getBoundingClientRect().top > 120) break;
            if (links[headings[i].id]) active = headings[i].id;
        }
        if (window.innerHeight + window.pageYOffset >= root.scrollHeight - 2) active = "api";
        if (active === current) return;
        if (links[current]) links[current].removeAttribute("aria-current");
        current = active;
        if (links[current]) links[current].setAttribute("aria-current", "location");
    }

    window.addEventListener("scroll", function () {
        if (!queued) { queued = true; window.requestAnimationFrame(track); }
    }, { passive: true });
    track();

    // small Lua and shell highlighter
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
        var source = code.textContent;
        if (code.className === "language-lua") code.innerHTML = paint(source, LUA);
        else if (/language-(sh|powershell)/.test(code.className)) code.innerHTML = paint(source, SHELL);
        if (code.className === "language-text") return;

        var button = document.createElement("button");
        button.type = "button";
        button.className = "copy";
        button.textContent = "Copy";
        button.addEventListener("click", function () {
            copyText(source).then(function () { return "Copied"; }, function () { return "Press Ctrl+C"; })
                .then(function (label) {
                    button.textContent = label;
                    setTimeout(function () { button.textContent = "Copy"; }, 1500);
                });
        });
        pre.appendChild(button);
    });
})();
