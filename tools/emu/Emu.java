import dan200.computercraft.api.filesystem.*;
import dan200.computercraft.api.lua.*;
import dan200.computercraft.api.peripheral.*;
import dan200.computercraft.core.*;
import dan200.computercraft.core.apis.TermMethods;
import dan200.computercraft.core.computer.*;
import dan200.computercraft.core.computer.mainthread.*;
import dan200.computercraft.core.filesystem.*;
import dan200.computercraft.core.metrics.*;
import dan200.computercraft.core.terminal.*;
import java.awt.image.BufferedImage;
import java.io.*; import java.nio.file.*; import java.util.*;
import java.util.concurrent.*;
import javax.imageio.ImageIO;

/** Runs a script against the real CC:T engine with simulated peripherals. See tools/test.py. */
public class Emu {
  static final Map<IComputerAccess,Computer> owners = new ConcurrentHashMap<>();
  static abstract class P implements IPeripheral {
    final Set<IComputerAccess> on = ConcurrentHashMap.newKeySet();
    public void attach(IComputerAccess c){ on.add(c); }
    public void detach(IComputerAccess c){ on.remove(c); }
    public boolean equals(IPeripheral o){ return o==this; }
    void fire(String e, Object... a){ for (var c : on) { var l=new ArrayList<Object>(List.of(c.getAttachmentName())); l.addAll(List.of(a)); c.queueEvent(e,l.toArray()); } }
  }
  public static class Mon extends TermMethods implements IPeripheral {
    final Terminal t = new Terminal(39,19,true); double scale=1; int bw,bh; volatile IComputerAccess on;
    Mon(int w,int h){bw=w;bh=h;size();}
    void size(){ t.resize((int)Math.round((bw-.3125)/(scale*6/64)),(int)Math.round((bh-.3125)/(scale*9/64))); }
    public Terminal getTerminal(){return t;} public String getType(){return "monitor";}
    public void attach(IComputerAccess c){on=c;} public void detach(IComputerAccess c){on=null;}
    public boolean equals(IPeripheral o){return o==this;}
    @LuaFunction public final double getTextScale(){return scale;}
    @LuaFunction public final void setTextScale(double s){ scale=s; size(); if(on!=null) on.queueEvent("monitor_resize",on.getAttachmentName()); }
  }
  public static class Speaker extends P {
    int notes; public String getType(){return "speaker";}
    @LuaFunction public final boolean playNote(String i, Optional<Double> v, Optional<Double> p) throws LuaException {
      if (p.orElse(12d)<0||p.orElse(12d)>24) throw new LuaException("bad pitch"); notes++; return true; }
  }
  public static class Keyboard extends P { final String prefix; Keyboard(String p){prefix=p;} public String getType(){return prefix+"keyboard";} }
  public static class Drive extends P {
    volatile File dir; Integer id; String label; final Map<IComputerAccess,String> mounts=new ConcurrentHashMap<>();
    public String getType(){return "drive";}
    void mount(IComputerAccess c){ mounts.put(c, c.mountWritable("disk", new WritableFileMount(dir,125000))); }
    public void attach(IComputerAccess c){ super.attach(c); if(dir!=null) mount(c); }
    void insert(File d, Integer i){ dir=d; id=i; for(var c:on) mount(c); fire("disk"); }
    void eject(){ dir=null; for(var c:on) c.unmount(mounts.remove(c)); fire("disk_eject"); }
    @LuaFunction public final boolean isDiskPresent(){return dir!=null;}
    @LuaFunction public final boolean hasData(){return dir!=null;}
    @LuaFunction public final Object getMountPath(IComputerAccess c){return mounts.get(c);}
    @LuaFunction public final Object getDiskID(){return dir==null?null:id;}
    @LuaFunction public final void setDiskLabel(Optional<String> l){label=l.orElse(null);}
  }
  public static class Modem extends P {
    static final List<Modem> all=new CopyOnWriteArrayList<>(); final Set<Integer> open=ConcurrentHashMap.newKeySet();
    { all.add(this); }
    public String getType(){return "modem";}
    @LuaFunction public final void open(int c){open.add(c);} @LuaFunction public final boolean isOpen(int c){return open.contains(c);}
    @LuaFunction public final void close(int c){open.remove(c);} @LuaFunction public final void closeAll(){open.clear();}
    @LuaFunction public final boolean isWireless(){return true;}
    @LuaFunction public final void transmit(int ch,int r,Object msg){ for(var m:all) if(m!=this&&m.open.contains(ch)) m.fire("modem_message",ch,r,msg,5); }
  }
  /** Tom's GPU with its real drawing code. Only the block handling is imitated, from GPUBlockEntity. */
  public static class Gpu extends P implements IDynamicPeripheral, com.tom.peripherals.gpu.BaseGPU.GPUContext, com.tom.peripherals.gpu.VRAM.VRAMObject {
    volatile int wallX,wallY; int maxX,maxY,size=16,syncs; int[][] screen=new int[16][16]; volatile int[][] front=screen; boolean refresh;
    final com.tom.peripherals.gpu.VRAM vram=new com.tom.peripherals.gpu.VRAM(16<<20);
    final Impl impl=new Impl(this);
    public static class Impl extends com.tom.peripherals.gpu.GPUImpl { final Gpu g; Impl(Gpu g){super(g);this.g=g;}
      @com.tom.peripherals.api.LuaMethod public void refreshSize(){ g.refresh=true; }
      @com.tom.peripherals.api.LuaMethod public void setSize(Object[] a){ int s=com.tom.peripherals.util.ParamCheck.getInt(a,0);
        if(s<16||s>64) throw new com.tom.peripherals.api.LuaException("bad size "+s); g.screen=new int[s*g.maxX][s*g.maxY]; g.size=s; }
      @Override @com.tom.peripherals.api.LuaMethod public Object[] getSize(){ return new Object[]{g.getWidth(),g.getHeight(),g.maxX,g.maxY,g.size}; } }
    Gpu(int x,int y){wallX=x;wallY=y;vram.alloc(this);}
    void tick(){ if(refresh){ refresh=false; if(wallX>0&&(wallX!=maxX||wallY!=maxY)){ maxX=wallX;maxY=wallY; screen=new int[maxX*size][maxY*size]; } } }
    public String getType(){return "tm_gpu";} public String[] getMethodNames(){return impl.getMethodNames();}
    public MethodResult callMethod(IComputerAccess c, ILuaContext x, int m, IArguments a) throws LuaException {
      var pc=new com.tom.peripherals.cc.CCComputer(c,x);
      try { return MethodResult.of(pc.mapTo(impl.callInt(pc,getMethodNames()[m],a.getAll()))); }
      catch(com.tom.peripherals.api.LuaException e){ throw com.tom.peripherals.cc.CCComputer.toLuaException(e); } catch(NoSuchMethodException e){ throw new LuaException("No such method"); } }
    public void set(int x,int y,int c){ screen[x][y]=c&0xFFFFFF; }
    public void sync(){ syncs++; var s=screen; var f=new int[s.length][]; for(int i=0;i<f.length;i++) f[i]=s[i].clone(); front=f; }
    public int getWidth(){return maxX*size;} public int getHeight(){return maxY*size;} public com.tom.peripherals.gpu.VRAM getVRam(){return vram;}
    public long getSize(){return 4L*maxX*size*maxY*size;}
    /** Reads Kova's text back from the pixels: 4x6 cells holding the 3x5 glyphs of font.lua. */
    boolean contains(String want){ int[][] f=front; int left=(f.length-316)/2, top=(f[0].length-228)/2; if(left<0||top<0) return false;
      for(int cy=0;cy<38;cy++){ var line=new StringBuilder(); for(int cx=0;cx<79;cx++){ int x=left+cx*4,y=top+cy*6,bg=f[x+3][y+5]; var key=new StringBuilder();
          for(int r=0;r<5;r++){ int n=0; for(int c=0;c<3;c++) n=n*2+(f[x+c][y+r]!=bg?1:0); key.append(n); } line.append(glyphs.getOrDefault(key.toString(),' ')); }
        // Two glyphs may look alike, so compare by looks.
        if(line.toString().contains(looks(want))) return true; } return false; }
    static String looks(String s){ var b=new StringBuilder(); for(char c:s.toUpperCase().toCharArray()) b.append(shapes.containsKey(c)?glyphs.get(shapes.get(c)):' '); return b.toString(); }
  }
  static final Map<String,Character> glyphs=new HashMap<>(); static final Map<Character,String> shapes=new HashMap<>();
  static void loadGlyphs(File lua) throws Exception {
    var m=java.util.regex.Pattern.compile("(?:\\[(['\"])(\\\\?.)\\1\\]|\\b([A-Z]))=\"([0-7]{5})\"").matcher(Files.readString(lua.toPath()));
    while(m.find()){ char c=m.group(3)!=null?m.group(3).charAt(0):m.group(2).charAt(m.group(2).length()-1); shapes.put(c,m.group(4)); glyphs.putIfAbsent(m.group(4),c); }
  }
  static final BufferedImage[] font=new BufferedImage[1];
  static void shot(Terminal t, File f) throws Exception {
    int w=t.getWidth(),h=t.getHeight(); var img=new BufferedImage(w*6,h*9,BufferedImage.TYPE_INT_RGB);
    synchronized(t){ for(int y=0;y<h;y++){ var tx=t.getLine(y); var fg=t.getTextColourLine(y); var bg=t.getBackgroundColourLine(y);
      for(int x=0;x<w;x++){ int c=tx.charAt(x);
        // Colour digit d is palette slot 15-d inside the mod.
        int F=Palette.encodeRGB8(t.getPalette().getColour(15-Character.digit(fg.charAt(x),16))), B=Palette.encodeRGB8(t.getPalette().getColour(15-Character.digit(bg.charAt(x),16)));
        for(int py=0;py<9;py++) for(int px=0;px<6;px++){ int a=font[0].getRGB(1+(c%16)*8+px,1+(c/16)*11+py)>>>24; img.setRGB(x*6+px,y*9+py,a>127?F:B); } } } }
    f.getParentFile().mkdirs(); ImageIO.write(img,"png",f);
  }
  static boolean contains(Terminal t,String s){ synchronized(t){ for(int y=0;y<t.getHeight();y++) if(t.getLine(y).toString().contains(s)) return true; } return false; }

  static class Metrics implements MetricsObserver { long worst,total,count; public void observe(Metric.Counter c){} public synchronized void observe(Metric.Event e,long v){ if(e==dan200.computercraft.core.metrics.Metrics.COMPUTER_TASKS){ count++; total+=v; worst=Math.max(worst,v);} } synchronized void reset(){worst=total=count=0;} }
  static ComputerContext ctx;
  static Computer make(int id, File root, Terminal t, Metrics m){
    return new Computer(ctx,new ComputerEnvironment(){ public int getDay(){return 1;} public double getTimeOfDay(){return 6;} public MetricsObserver getMetrics(){return m;} public WritableMount createRootMount(){return new WritableFileMount(root,1000000);} },t,id);
  }
  public static void main(String[] a) throws Exception {
    Path lua=Path.of(a[0]); font[0]=ImageIO.read(new File(a[1])); File work=new File(a[2]); var script=Files.readAllLines(Path.of(a[3])); File shots=new File(a[4]);
    GlobalEnvironment g=new GlobalEnvironment(){
      public String getHostString(){return "ComputerCraft 1.122.0 (Minecraft 26.3)";} public String getUserAgent(){return "emu";}
      public Mount getRomMount(){return new FileMount(lua.resolve("rom"));}
      public InputStream getLuaBios(){ try{return Files.newInputStream(lua.resolve("bios.lua"));}catch(IOException e){throw new UncheckedIOException(e);} } };
    var building=ComputerContext.builder(g).computerThreads(1).mainThreadScheduler(new NoWorkMainThreadScheduler());
    var http=new dan200.computercraft.core.apis.http.NettyHttp();
    for(String l:script) if(l.startsWith("http games")){ // the project's own games folder, as a website on this computer
      http.setConfig(dan200.computercraft.core.apis.http.NettyHttp.LOCAL_NETWORK_CONFIG);
      var web=com.sun.net.httpserver.HttpServer.create(new java.net.InetSocketAddress("127.0.0.1",Integer.parseInt(l.split(" ")[2])),0);
      web.createContext("/",x->{ File f=new File(work,"games"+x.getRequestURI().getPath()); byte[] b=f.isFile()?Files.readAllBytes(f.toPath()):new byte[0];
        x.sendResponseHeaders(f.isFile()?200:404,b.length==0?-1:b.length); x.getResponseBody().write(b); x.close(); });
      web.start(); }
    ctx=(script.stream().anyMatch(l->l.startsWith("http"))?building.http(http):building.disableHttp()).build();
    var term=new Terminal(51,19,true); var metrics=new Metrics(); var c=make(0,new File(work,"computer"),term,metrics); var env=c.getEnvironment();
    var pterm=new Terminal(26,20,true); Computer pad=null; Mon mon=null; Drive drive=null; Speaker sp=null; Keyboard kb=null; Gpu gpu=null;
    com.tom.peripherals.gpu.font.FontManager.init(); loadGlyphs(new File(work,"computer/kova/font.lua"));
    int fails=0, tick=0;
    script: for(String raw: script){ String line=raw.strip(); if(line.isEmpty()||line.startsWith("#")) continue; String[] p=line.split(" ",2); String arg=p.length>1?p[1]:""; String[] w=arg.split(" ");
      switch(p[0]){
        case "monitor" -> env.setPeripheral(ComputerSide.RIGHT, mon=new Mon(Integer.parseInt(w[0]),Integer.parseInt(w[1])));
        case "nomonitor" -> env.setPeripheral(ComputerSide.RIGHT,null);
        case "gpu" -> { env.setPeripheral(ComputerSide.FRONT, gpu=new Gpu(Integer.parseInt(w[0]),Integer.parseInt(w[1]))); }
        case "gpuwall" -> { gpu.wallX=Integer.parseInt(w[0]); gpu.wallY=Integer.parseInt(w[1]); }
        case "nogpu" -> { env.setPeripheral(ComputerSide.FRONT,null); gpu=null; }
        case "gputouch" -> gpu.fire("tm_monitor_touch",Integer.parseInt(w[0]),Integer.parseInt(w[1]),false);
        case "gpupixel" -> { int px=gpu.front[Integer.parseInt(w[0])][Integer.parseInt(w[1])]; boolean same=px==Integer.parseInt(w[2],16); if(!same) fails++; System.out.printf("%s: pixel %s is %06x%n",same?"ok":"FAIL",arg,px); }
        case "gpusyncs" -> { int most=Integer.parseInt(w[0]); boolean fine=gpu.syncs<=most; if(!fine) fails++; System.out.println((fine?"ok":"FAIL")+": "+gpu.syncs+" syncs, at most "+most); gpu.syncs=0; }
        case "gpushot" -> { int[][] f=gpu.front; var img=new BufferedImage(f.length,f[0].length,BufferedImage.TYPE_INT_RGB); for(int x=0;x<f.length;x++) for(int y=0;y<f[0].length;y++) img.setRGB(x,y,f[x][y]); shots.mkdirs(); ImageIO.write(img,"png",new File(shots,w[0]+".png")); }
        case "drive" -> env.setPeripheral(ComputerSide.LEFT, drive=new Drive());
        case "speaker" -> env.setPeripheral(ComputerSide.TOP, sp=new Speaker());
        case "modem" -> env.setPeripheral(ComputerSide.BACK, new Modem());
        case "keyboard" -> env.setPeripheral(ComputerSide.BOTTOM, kb=new Keyboard(arg.equals("tom")?"tm_":""));
        case "nokeyboard" -> env.setPeripheral(ComputerSide.BOTTOM, null);
        case "bkey" -> kb.fire(kb.prefix+"keyboard_key",Integer.parseInt(w[0]),w.length>1);
        case "bkeyup" -> kb.fire(kb.prefix+"keyboard_key_up",Integer.parseInt(w[0]));
        case "http" -> {}
        case "on" -> c.turnOn();
        case "restart" -> c.reboot();
        case "insert" -> { File d=new File(work,w[0]); d.mkdirs(); drive.insert(d, w.length>1?null:Integer.valueOf(7)); }
        case "eject" -> drive.eject();
        case "padon" -> { pad=make(5,new File(work,w[0]),pterm,new Metrics()); pad.getEnvironment().setPeripheral(ComputerSide.BACK,new Modem()); pad.turnOn(); }
        case "padoff" -> { pad.shutdown(); }
        case "key","keyup" -> c.queueEvent(p[0].equals("key")?"key":"key_up", p[0].equals("key")?new Object[]{Integer.parseInt(w[0]),false}:new Object[]{Integer.parseInt(w[0])});
        case "char" -> c.queueEvent("char",new Object[]{arg});
        case "type" -> { for(char ch:arg.toCharArray()) c.queueEvent("char",new Object[]{String.valueOf(ch)}); }
        case "paste" -> c.queueEvent("paste",new Object[]{arg});
        case "tap" -> { for(String k:w){ // 341+86 holds Ctrl while tapping V
          var held=k.split("\\+"); for(String h:held) c.queueEvent("key",new Object[]{Integer.parseInt(h),false}); for(String h:held) c.queueEvent("key_up",new Object[]{Integer.parseInt(h)}); } }
        case "click","drag" -> { c.queueEvent(p[0].equals("click")?"mouse_click":"mouse_drag",new Object[]{w.length>2?Integer.parseInt(w[2]):1,Integer.parseInt(w[0]),Integer.parseInt(w[1])}); }
        case "up" -> c.queueEvent("mouse_up",new Object[]{1,Integer.parseInt(w[0]),Integer.parseInt(w[1])});
        case "scroll" -> c.queueEvent("mouse_scroll",new Object[]{Integer.parseInt(w[0]),5,5});
        case "has","hasnt" -> { String s=arg.substring(w[0].length()+1); File f=new File(work,w[0].replace("%20"," ")); boolean in=f.exists()&&Files.readString(f.toPath()).contains(s.replace("\\n","\n")); boolean fine=in==p[0].equals("has"); if(!fine) fails++; System.out.println((fine?"ok: ":"FAIL: ")+raw); }
        case "bchar" -> kb.fire(kb.prefix+"keyboard_char",arg);
        case "pchar" -> pad.queueEvent("char",new Object[]{arg});
        case "pkey","pkeyup" -> pad.queueEvent(p[0].equals("pkey")?"key":"key_up", p[0].equals("pkey")?new Object[]{Integer.parseInt(w[0]),false}:new Object[]{Integer.parseInt(w[0])});
        case "touch" -> mon.on.queueEvent("monitor_touch",mon.on.getAttachmentName(),Integer.parseInt(w[0]),Integer.parseInt(w[1]));
        case "rs" -> { c.getRedstone().setInput(ComputerSide.valueOf(w[0].toUpperCase()),Integer.parseInt(w[1]),0); }
        case "terminate" -> c.queueEvent("terminate",null);
        case "wait" -> { int n=Integer.parseInt(w[0]); for(int i=0;i<n;i++){ c.tick(); if(gpu!=null) gpu.tick(); if(pad!=null) pad.tick(); Thread.sleep(16); tick++; } }
        case "until" -> { String s=arg.substring(w[0].length()+1); int n=0; while(!(w[0].equals("gpu")?gpu.contains(s):contains(w[0].equals("term")?term:w[0].equals("pad")?pterm:mon.t,s))&&n++<150){ c.tick(); if(gpu!=null) gpu.tick(); if(pad!=null) pad.tick(); Thread.sleep(16);} if(n>=150){ fails++; System.out.println("FAIL: never saw '"+s+"' on "+w[0]); break script; } else System.out.println("ok: "+s); }
        case "absent" -> { String s=arg.substring(w[0].length()+1); if(w[0].equals("gpu")?gpu.contains(s):contains(w[0].equals("term")?term:mon.t,s)){fails++; System.out.println("FAIL: unexpected '"+s+"'");} else System.out.println("ok: no "+s); }
        case "file" -> { boolean e=new File(work,w[0]).exists(); boolean want=w.length<2; if(e!=want){fails++;System.out.println("FAIL: file "+arg);} else System.out.println("ok: file "+arg); }
        case "notes" -> { if(sp.notes==0){fails++;System.out.println("FAIL: no notes");} else System.out.println("ok: notes "+sp.notes); }
        case "perfreset" -> metrics.reset();
        case "perf" -> System.out.printf("perf: avg %.2f ms, worst %.2f ms over %d tasks%n",metrics.total/1e6/Math.max(1,metrics.count),metrics.worst/1e6,metrics.count);
        case "shot" -> shot(mon.t,new File(shots,w[0]+".png"));
        case "tshot" -> shot(w[0].startsWith("pad")?pterm:term,new File(shots,w[0]+".png"));
        case "dump" -> { for(int y=0;y<19;y++) System.out.println("|"+term.getLine(y)); }
        default -> throw new RuntimeException("Unknown command "+line);
      } }
    if(fails>0) for(int y=0;y<19;y++){ String s=term.getLine(y).toString().stripTrailing(); if(!s.isEmpty()) System.out.println("  term| "+s); }
    System.out.println(fails==0?"PASS":"FAILED "+fails); System.exit(fails==0?0:1);
  }
}
