import {api,site} from "../admin-local-stack.mjs";

// Exercise the same local routes Flutter uses, with two fresh Auth users.
// No checkout, product edits, payment, location search or hosted calls.
export async function smokeShop(key,buyer,other) {
  const need=(ok,step)=>{if(!ok) throw new Error("Toko A5: "+step);};
  async function call(path,actor,body,expected,method=body?"POST":"GET"){
    const response=await fetch(api+"/functions/v1/shop-local/"+path,{
      method,signal:AbortSignal.timeout(10000),redirect:"error",
      headers:{origin:site,apikey:key,"content-type":"application/json",
        ...(actor?{authorization:"Bearer "+actor.token}:{}),
        ...(method==="GET"?{prefer:"count=exact"}:{})},
      body:body?JSON.stringify(body):undefined,
    });
    const label=method+" "+path.split("?")[0]+" "+response.status;
    need(expected?response.status===expected:response.ok,label);
    if(expected===404) return;
    need(response.headers.get("access-control-allow-origin")===site,label+" CORS");
    const raw=await response.text();
    return raw && response.ok ? JSON.parse(raw) : null;
  }
  await call("profiles",null,null,401);
  await call("rpc/commit_checkout_v2",buyer,{},404);
  await call("products",buyer,{},405);
  await call("cart_items",buyer,null,422,"DELETE");
  await call("rpc/increment_cart_item",null,null,204,"OPTIONS");
  const products=await call("products?select=id,stock,reserved_stock,product_images(product_id,image_url)&is_active=eq.true&is_bundle=eq.false&product_images.order=sort_order.asc,id.asc&product_images.limit=1");
  need(products.every(p=>Array.isArray(p.product_images) && p.product_images.length<=1 &&
    p.product_images.every(image=>image.product_id===p.id)),"sampul galeri katalog");
  const product=products.find(row=>row.stock-row.reserved_stock>0);
  need(product,"tidak ada barang tersedia");
  const profile=await call("profiles?select=id,role",buyer);
  need(profile.length===1 && profile[0].id===buyer.id && profile[0].role==="user","profil pemilik");
  for(const path of ["addresses","orders","cart_items"]) {
    need((await call(path+"?select=id",buyer)).length===0,"isolasi "+path);
  }
  await call("rpc/increment_cart_item",buyer,{p_product_id:product.id,p_quantity:1});
  const items=await call("cart_items?select=id,quantity,product:products(id,product_images(product_id,image_url))&product.product_images.order=sort_order.asc,id.asc&product.product_images.limit=1",buyer);
  need(items.length===1 && items[0].product.id===product.id && items[0].quantity===1,"isi keranjang");
  need(JSON.stringify(items[0].product.product_images)===JSON.stringify(product.product_images),"sampul keranjang");
  const id=items[0].id;
  try {
    need(!(await call("cart_items?select=id",other)).some(row=>row.id===id),"pemisahan akun");
    await call("cart_items?id=eq."+id,other,null,null,"DELETE");
    need((await call("cart_items?select=id",buyer)).length===1,"proteksi penghapusan");
    await call("rpc/set_cart_item_quantity",buyer,{p_cart_item_id:id,p_quantity:1});
  } finally {
    await call("cart_items?id=eq."+id,buyer,null,null,"DELETE");
  }
  need((await call("cart_items?select=id",buyer)).length===0,"hapus sendiri");
  console.log("PASS toko: katalog anonim, profil, alamat, pesanan, RPC keranjang dan isolasi dua akun.");
}
