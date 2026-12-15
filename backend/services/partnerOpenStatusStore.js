'use strict';

const states = new Map();

async function get(partnerId) {
  if (!states.has(partnerId)) return true;
  return !!states.get(partnerId);
}

async function set(partnerId, isOpen) {
  states.set(partnerId, !!isOpen);
  return !!isOpen;
}

function resetForTests() {
  states.clear();
}

module.exports = { get, set, resetForTests };
