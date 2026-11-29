// Serves latest.json from public/ and sends app downloads to their GitHub release.
const RELEASES = "https://github.com/Spider2742/typoer-releases/releases/download";
const PACKAGE = /^Typoer-(\d+\.\d+\.\d+)\.apk$/;

export default {
  async fetch(request, env) {
    const file = new URL(request.url).pathname.split("/").pop();
    const match = file.match(PACKAGE);
    if (match) return Response.redirect(`${RELEASES}/v${match[1]}/${file}`, 302);
    return env.ASSETS.fetch(request);
  },
};
