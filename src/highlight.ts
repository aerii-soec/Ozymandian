const TOKEN =
  /(--\[\[[\s\S]*?\]\]|--[^\n]*)|("(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*'|`(?:\\.|[^`\\])*`)|\b(local|function|end|if|then|else|elseif|for|in|do|while|repeat|until|return|break|continue|and|or|not|nil|true|false|type|export)\b|\b(\d+(?:\.\d+)?)\b/g;

const COLORS = ["#6f6652", "#a9bd7a", "#d3a35b", "#d98b6a"];

const escape = (text: string) => text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");

export function highlight(source: string): string {
  let out = "";
  let last = 0;
  for (const match of source.matchAll(TOKEN)) {
    const kind = match.slice(1).findIndex((group) => group !== undefined);
    out += escape(source.slice(last, match.index));
    out += `<span style="color:${COLORS[kind]}">${escape(match[0])}</span>`;
    last = match.index + match[0].length;
  }
  return out + escape(source.slice(last));
}
