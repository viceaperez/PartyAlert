const fs=require("fs"),path=require("path");
const root=process.argv[2]||path.join(__dirname,"..");
const files=fs.readFileSync(path.join(root,"PartyAlert.toc"),"utf8").split(/\r?\n/).filter(l=>l&&!l.startsWith("#"));
const FILES=files.flatMap(f=>f.endsWith(".xml")?[...fs.readFileSync(path.join(root,f.split("\\").join("/")),"utf8").matchAll(/<Script file="([^"]+)"/g)].map(m=>f.replace(/[^\\]+$/,"")+m[1]):[f]).map(name=>({name,src:fs.readFileSync(path.join(root,name.split(String.fromCharCode(92)).join("/")),"utf8")}));
require("./elune").run({script:path.join(__dirname,"harness.lua"),globals:{FILES}});
