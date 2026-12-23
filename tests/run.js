const fs=require("fs"),path=require("path");
const root=process.argv[2]||path.join(__dirname,"..");
const files=fs.readFileSync(path.join(root,"PartyAlert.toc"),"utf8").split(/\r?\n/).filter(l=>l&&!l.startsWith("#"));
const FILES=files.map(name=>({name,src:fs.readFileSync(path.join(root,name.split(String.fromCharCode(92)).join("/")),"utf8")}));
require("./elune").run({script:path.join(__dirname,"harness.lua"),globals:{FILES}});
