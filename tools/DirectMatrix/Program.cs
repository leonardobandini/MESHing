using System.Globalization;
using System.Reflection;
using System.Text.Json;
using System.Text.RegularExpressions;
using CSiAPIv1;

internal sealed class Callback : cPluginCallback {
    public int Result = -1;
    public int ErrorFlag => Result;
    public bool Finished => Result != -1;
    public void Finish(int code) => Result = code;
}
internal static class Program {
    static void Check(int code, string op) { if(code!=0) throw new Exception($"{op}: {code}"); }
    static void Env(string name,string value) => Environment.SetEnvironmentVariable(name,value);
    static string[] Names(cSapModel model) {
        int n=0;string[] a=null;Check(model.AreaObj.GetNameList(ref n,ref a),"list");return a.Order().ToArray();
    }
    [STAThread] static int Main(string[] args) {
        // PID supplied by coordinator; no fallback to another user's active instance.
        var (pid,product,version)=(int.Parse(args[0]),args[1],args[2]);
        var root=args[3];var run=args[4];Directory.CreateDirectory(run);
        var contract=Assembly.LoadFrom(args[5]).GetType("SapQuadTransitionPlugin.cPlugin",true);
        cOAPI app=null;
        try {
            var h=(cHelper)new Helper();
            for(int i=0;i<90 && app==null;i++){
                try { app=h.GetObjectProcess(product=="SAP2000"?"CSI.SAP2000.API.SapObject":"CSI.CSiBridge.API.SapObject",pid); }catch(System.Runtime.InteropServices.COMException){}
                if(app==null) Thread.Sleep(1000);
            }
            if(app==null) throw new Exception($"Missing {product} PID {pid}");
            var m=app.SapModel;string ver="";double number=0;Check(m.GetVersion(ref ver,ref number),"version");
            if(!ver.StartsWith(version+".")) throw new Exception("Unexpected host "+ver);
            string seed=Path.GetFullPath(run+"-startup.sdb");
            bool ready=false;
            for(int i=0;i<120&&!ready;i++){
                try {ready=string.Equals(m.GetModelFilename(true),seed,StringComparison.OrdinalIgnoreCase) && Names(m).Length>0;}catch(Exception){}
                if(!ready) Thread.Sleep(1000);
            }
            if(!ready)throw new Exception("Host did not open owned startup model: "+seed);
            Console.WriteLine($"READY {product} {ver} PID={pid}");
            using var manifest=JsonDocument.Parse(File.ReadAllText(Path.Combine(root,"examples/atomic/manifest.json")));
            foreach(var item in args.Skip(6)){
                bool undo=item.StartsWith("undo:");string id=undo?item.Substring(5):item;
                var entry=manifest.RootElement.EnumerateArray().Single(e=>e.GetProperty("id").GetString()==id);
                string Text(string key,string def="")=>entry.TryGetProperty(key,out var v)?v.ToString():def;
                var dir=Path.Combine(run,(undo?"undo-":"")+id);Directory.CreateDirectory(dir);
                var input=Path.Combine(dir,"input.sdb");File.Copy(Path.Combine(root,"examples/atomic/models",id+".sdb"),input);
                Check(m.File.OpenFile(input),"open");var model=Path.Combine(dir,id+(product=="SAP2000"?".sdb":".bdb"));Check(m.File.Save(model),"save working copy");
                var before=Names(m);Check(m.SelectObj.ClearSelection(),"clear");
                foreach(string kind in new[]{"areas","points","frames"})if(entry.TryGetProperty(kind,out var arr))foreach(var v in arr.EnumerateArray()){
                    string name=v.GetString();Check(kind=="areas"?m.AreaObj.SetSelected(name,true):kind=="points"?m.PointObj.SetSelected(name,true):m.FrameObj.SetSelected(name,true),"select "+name);}
                Env("SAP_QUAD_ATOMIC_SIZE",Text("maxSize")+"m");Env("SAP_QUAD_ATOMIC_PROFILE",Text("profile"));
                Env("SAP_QUAD_ATOMIC_HOLE_GROUP",Text("circularGroup"));Env("SAP_QUAD_ATOMIC_DIAMETER",Text("diameter","0.05")+"m");
                Env("SAP_QUAD_ATOMIC_OPENING_GROUP",Text("openingGroup"));Env("SAP_QUAD_ATOMIC_SYMMETRY",Text("symmetry")=="True"?"1":"0");
                Env("SAP_QUAD_ATOMIC_FAST",Text("fast")=="False"?"0":"1");Env("SAP_QUAD_ATOMIC_WORKERS","1");
                Env("SAP_QUAD_ATOMIC_BACKUP","0");Env("SAP_QUAD_ATOMIC_UNDO",undo?"1":"0");Env("SAP_QUAD_ATOMIC_APPLY_BEFORE_UNDO",undo?"1":"0");
                Env("SAP_GMSH_V2_ATOMIC_EXAMPLES","1");Env("SAP_GMSH_V2_ATOMIC_UI_PREVIEW","1");Env("SAP_GMSH_V2_ATOMIC_OGRID",Text("circularGroup")!=""?"1":null);
                Env("SAP_GMSH_V2_SETTINGS_TRACE_DIR",dir);Env("SAP_QUAD_TEST_UPDATE_MANIFEST_JSON","{}");
                Env("SAP_GMSH_V2_SETTINGS_PATH",Path.Combine(dir,"options.json"));string err=Path.Combine(dir,"error.txt"),trace=Path.Combine(dir,"completed.txt");
                Env("SAP_QUAD_AUTOMATION_ERROR",err);Env("SAP_QUAD_COMPLETION_TRACE",trace);Env("SAP_QUAD_UNDO_TRACE",Path.Combine(dir,"undo.txt"));
                var callback=new Callback();object[] call={m,callback};contract.GetMethod("Main").Invoke(Activator.CreateInstance(contract),call);
                if(callback.Result!=0 || File.Exists(err))throw new Exception(id+" callback "+callback.Result+" "+(File.Exists(err)?File.ReadAllText(err):""));
                var after=Names(m);
                if(undo){if(!after.SequenceEqual(before)||!File.Exists(Path.Combine(dir,"undo.txt"))) throw new Exception(id+" undo mismatch");}
                else {var text=File.ReadAllText(trace);if(!Regex.IsMatch(text,@"(?m)^elements=[1-9]\d*\s*$")||!Regex.IsMatch(text,$@"(?m)^after_mesh_areas={after.Length}(?:\s|$)"))throw new Exception(id+" apply mismatch");}
                Check(m.File.Save(model),"save result");Check(m.File.OpenFile(model),"reopen");
                if(!Names(m).SequenceEqual(after))throw new Exception(id+" persisted areas mismatch");
                Console.WriteLine($"PASS {item} before={before.Length} after={after.Length}");
            }
            return 0;
        }catch(Exception e){Console.Error.WriteLine(e);return 1;}
        finally{try{if(app!=null)app.ApplicationExit(false);}catch(Exception e){Console.Error.WriteLine("Close: "+e.Message);}}
    }
}
