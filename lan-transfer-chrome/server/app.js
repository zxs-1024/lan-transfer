'use strict';

const http = require('node:http');
const { version } = require('../package.json');
const { DEFAULT_PORT, normalizeFileName } = require('./config');
const { getLanAddresses } = require('./network');
const { setSecurityHeaders, sendJson, parseByteRange } = require('./http');
const { createStorage } = require('./storage');
const { createRequestHandler } = require('./routes');

async function startServer({ host = '0.0.0.0', port = DEFAULT_PORT, dataDir } = {}) {
  const storage = await createStorage(dataDir);
  const instanceInfo = {
    version,
    port
  };
  const requestHandler = createRequestHandler(storage, instanceInfo);

  const server = http.createServer((req, res) => {
    requestHandler(req, res).catch((error) => {
      console.error(error);
      if (res.headersSent) {
        res.destroy();
        return;
      }
      setSecurityHeaders(res);
      sendJson(res, 500, { error: 'Internal server error.' });
    });
  });

  server.on('clientError', (_error, socket) => {
    if (!socket.writable) return;
    socket.end('HTTP/1.1 400 Bad Request\r\nConnection: close\r\n\r\n');
  });

  await new Promise((resolve, reject) => {
    server.once('error', reject);
    server.listen(port, host, () => {
      server.off('error', reject);
      instanceInfo.port = server.address().port;
      resolve();
    });
  });

  const actualPort = instanceInfo.port;
  const lanAddresses = getLanAddresses(actualPort);

  return {
    server,
    storage,
    port: actualPort,
    token: storage.token,
    lanAddresses,
    getLanAddresses: () => getLanAddresses(actualPort),
    close: () => new Promise((resolve, reject) => {
      server.closeIdleConnections?.();
      server.closeAllConnections?.();
      server.close((error) => (error ? reject(error) : resolve()));
    })
  };
}

module.exports = {
  createStorage,
  createRequestHandler,
  startServer,
  normalizeFileName,
  getLanAddresses,
  parseByteRange
};
