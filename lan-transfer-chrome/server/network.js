'use strict';

const os = require('node:os');

const PREFERRED_INTERFACES = ['en0', 'en1', 'eth0', 'Wi-Fi', 'wlan0'];
const IGNORED_INTERFACE_PATTERN = /^(utun|tun|tap|docker|veth|bridge|awdl|llw|lo)/i;

function isLoopback(address) {
  return address === '127.0.0.1' || address === '::1' || address === '::ffff:127.0.0.1';
}

function isPrivateIpv4(address) {
  const parts = String(address || '').split('.').map(Number);
  if (parts.length !== 4 || parts.some((part) => !Number.isInteger(part) || part < 0 || part > 255)) {
    return false;
  }
  return parts[0] === 10
    || (parts[0] === 172 && parts[1] >= 16 && parts[1] <= 31)
    || (parts[0] === 192 && parts[1] === 168);
}

function getLanAddresses(port, interfaces = os.networkInterfaces()) {
  const candidates = [];

  for (const [name, addresses] of Object.entries(interfaces || {})) {
    for (const entry of addresses || []) {
      if (entry.family !== 'IPv4' || entry.internal || !isPrivateIpv4(entry.address)) continue;
      const preferredIndex = PREFERRED_INTERFACES.indexOf(name);
      const rank = IGNORED_INTERFACE_PATTERN.test(name)
        ? 100
        : (preferredIndex === -1 ? 20 : preferredIndex);
      candidates.push({
        interface: name,
        address: entry.address,
        url: `http://${entry.address}:${port}/`,
        rank
      });
    }
  }

  candidates.sort((left, right) => left.rank - right.rank || left.address.localeCompare(right.address));
  return candidates.map(({ rank, ...entry }) => entry);
}

module.exports = {
  isLoopback,
  isPrivateIpv4,
  getLanAddresses
};
