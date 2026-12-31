// Executed once per startup inside the isolated Storage container.
const base = "http://127.0.0.1:5000/bucket";
const headers = {
  authorization: "Bearer " + process.env.SERVICE_KEY,
  "content-type": "application/json",
};
const bucket = {
  id: "product-photos", name: "product-photos", public: true,
  allowed_mime_types: ["image/jpeg"], file_size_limit: 393216,
};
const request = (path, init) => fetch(base + path, {
  headers, redirect:"error", signal:AbortSignal.timeout(6000), ...init,
});
const list = await request("");
if (!list.ok) throw Error("Storage bucket inventory unavailable");
if (!(await list.json()).some(b => b.id === bucket.id)) {
  const result = await request("",{method:"POST", body:JSON.stringify(bucket)});
  if (!result.ok) throw Error("Storage bucket creation failed");
}
const result = await request("/" + bucket.id);
if (!result.ok) throw Error("Storage bucket unavailable");
const row = await result.json();
if (row.public !== true || Number(row.file_size_limit) !== bucket.file_size_limit ||
    row.allowed_mime_types?.length !== 1 || row.allowed_mime_types[0] !== "image/jpeg") {
  throw Error("Unexpected photo bucket configuration");
}
