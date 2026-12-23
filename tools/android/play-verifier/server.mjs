// Standalone service, isolated from Acorn Family. Never log request bodies,
// upstream URLs, error objects, receipts, account details or OAuth credentials.
import { createServer } from 'node:http';
import { pathToFileURL } from 'node:url';
import { GoogleAuth } from 'google-auth-library';

const PACKAGE = 'com.omegasyrus.acornmath';
const PRODUCT = 'acorn_arithmetic_full';
const endpoint = 'https://androidpublisher.googleapis.com/androidpublisher/v3/applications/'
  + PACKAGE + '/purchases/productsv2/tokens/';
const auth = new GoogleAuth({ scopes: ['https://www.googleapis.com/auth/androidpublisher'] });

async function lookup(token) {
  const client = await auth.getClient();
  const response = await client.request({
    url: endpoint + encodeURIComponent(token), method: 'GET',
    timeout: 8000, retry: false, redirect: 'error'
  });
  return response.data;
}

export function decision(purchase) {
  const items = purchase?.productLineItem;
  if (!Array.isArray(items) || items.length !== 1 || items[0]?.productId !== PRODUCT) return 'invalid';
  const state = purchase.purchaseStateContext?.purchaseState;
  if (state === 'CANCELLED') return 'revoked';
  if (state === 'PENDING') return 'pending';
  if (state !== 'PURCHASED') return 'invalid';
  const offer = items[0].productOfferDetails;
  if (offer?.rentOfferDetails || offer?.preorderOfferDetails || (offer?.quantity ?? 1) !== 1) return 'invalid';
  if (offer?.consumptionState === 'CONSUMPTION_STATE_CONSUMED' || offer?.refundableQuantity === 0) return 'revoked';
  return 'owned';
}

export function server(query = lookup) {
  return createServer({ requestTimeout: 12000, headersTimeout: 8000 }, async (req, res) => {
    const reply = (code, state) => {
      res.writeHead(code, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' });
      res.end(JSON.stringify({ state }));
    };
    if (req.method !== 'POST' || req.url !== '/verify') return reply(404, 'invalid');
    const size = Number(req.headers['content-length']);
    if (!Number.isInteger(size) || size < 1 || size > 4096 ||
        req.headers['content-type']?.split(';')[0] !== 'application/json') return reply(400, 'invalid');
    let token;
    try {
      const chunks = [];
      for await (const part of req) chunks.push(part);
      const body = JSON.parse(Buffer.concat(chunks).toString('utf8'));
      token = body.token;
      if (Object.keys(body).length !== 1 || typeof token !== 'string' ||
          !/^[A-Za-z0-9._~+=\/-]{1,3500}$/.test(token) || token === '.' || token === '..') {
        return reply(400, 'invalid');
      }
    } catch {
      return reply(400, 'invalid');
    }
    try {
      return reply(200, decision(await query(token)));
    } catch {
      // Do not infer revocation from transport, permissions, propagation or quota errors.
      return reply(503, 'unavailable');
    }
  });
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  server().listen(Number(process.env.PORT || 8080));
}
