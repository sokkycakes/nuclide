// Exercise the actual QML update decision with a simulated manifest response.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const qml = fs.readFileSync(path.join(__dirname, '../app/main.qml'), 'utf8');
const start = qml.indexOf('    function compareBuildVersions(');
const end = qml.indexOf('    function playGame(', start);
assert(start >= 0 && end > start);

function check(local, remote, status = 200) {
    let action;
    class Request {
        static DONE = 4;
        open() {}
        send() {
            this.readyState = Request.DONE;
            this.status = status;
            this.responseText = JSON.stringify({ version: remote });
            this.onreadystatechange();
        }
    }
    const context = {
        window: { localVersion: local, manifestURL: 'https://example.invalid/manifest.json' },
        form: {}, XMLHttpRequest: Request,
        setBusy() {}, setProgress() {},
        setAction(label, enabled) { action = { label, enabled }; }
    };
    vm.createContext(context);
    vm.runInContext(qml.slice(start, end), context);
    context.checkForUpdates();
    return { available: context.window.updateAvailable, message: context.form.message, action };
}

for (const [local, remote] of [
    ['2026.0918.0918', '2026.0916.1544'],
    ['2026.1001.0000', '2026.0930.2359'],
    ['2027.0101.0000', '2026.1231.2359'],
    ['1.10', '1.9']
]) {
    const result = check(local, remote);
    assert.equal(result.available, false);
    assert.match(result.message, /Local build is newer/);
    assert.equal(result.action.label, 'Check');
    const upgrade = check(remote, local);
    assert.equal(upgrade.available, true);
    assert.match(upgrade.message, /New build available/);
}
for (const [local, remote] of [['2026.0918.0918', '2026.0918.0918'], ['1.09', '1.9.0']]) {
    const result = check(local, remote);
    assert.equal(result.available, false);
    assert.equal(result.message, 'Build is up to date');
    assert.equal(result.action.label, 'Check');
}
assert.equal(check('', '2026.0918.0918').available, true);
assert.match(check('custom-a', 'custom-b').message, /Different build available/);
assert.equal(check('custom-a', 'custom-a').action.label, 'Check');
assert.equal(check('2026.0918.0918', ' 2026.0918.0918\n').action.label, 'Check');
assert.equal(check('2026.0918.0918', '').available, false);
assert.equal(check('2026.0918.0918', '2026.0919.0000', 503).available, false);
console.log('PASS: older/newer releases, month/year boundaries, numeric ordering, equal builds, first install, custom labels and failed checks.');
