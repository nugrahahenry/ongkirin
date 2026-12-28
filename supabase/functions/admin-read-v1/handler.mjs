import { handleAdminRead } from "../_shared/admin_read.mjs";

const scopes = new Map([
  ["ADM-CAP", "own"],
  ["ADM-STORES", "demo"],
  ["ADM-PROFILE", "own"],
]);

export function handleAdminA1(request, dependencies) {
  return handleAdminRead(request, dependencies, {
    version: 1,
    maxBodyBytes: 512,
    scopeFor: (operation) => scopes.get(operation),
    readParameters: (body) => Object.keys(body).length === 1 ? {} : null,
    projectData: (data) => data,
  });
}
