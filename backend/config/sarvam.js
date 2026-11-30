'use strict';

function config() {
  return {
    apiKey: process.env.SARVAM_API_KEY || '',
    orgId: process.env.SARVAM_ORG_ID || '',
    workspaceId: process.env.SARVAM_WORKSPACE_ID || '',
    agentId: process.env.SARVAM_AGENT_ID || '',
    agentVersion: Number(process.env.SARVAM_AGENT_VERSION || 0),
    connectionId: process.env.SARVAM_CONNECTION_ID || '',
    phoneNumber: process.env.SARVAM_PHONE_NUMBER || '',
    webhookUrl: process.env.SARVAM_WEBHOOK_URL || '',
    webhookSecret: process.env.SARVAM_WEBHOOK_SECRET || '',
    initialLanguage: process.env.SARVAM_INITIAL_LANGUAGE || 'Tamil',
  };
}

function configured() {
  const c = config();
  return Boolean(
    c.apiKey &&
      c.orgId &&
      c.workspaceId &&
      c.agentId &&
      Number.isInteger(c.agentVersion) &&
      c.agentVersion > 0 &&
      c.connectionId &&
      c.phoneNumber,
  );
}

function notConfiguredError() {
  const err = new Error('voice service is not configured');
  err.status = 503;
  err.code = 'voice_not_configured';
  return err;
}

module.exports = { config, configured, notConfiguredError };
