import SwiftUI

struct SecretView:View {
    let personID:String
    var onFinish:()->Void = {}
    var onChat:()->Void = {}
    /// Villager's on-screen suspicion. Held in memory by GameScreen only.
    @Binding var suspicion:String
    @EnvironmentObject var store:GameStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var revealed=false
    @State private var target=""
    @State private var confirm=false
    var s:Snapshot? {store.online ? store.snapshot : store.localView(for:personID)}
    var body:some View{
        NavigationStack{
            ScrollView{
                VStack(spacing:20){
                    if let s {
                        Text(s.name(personID))
                            .font(NightType.heading(.title2,strong:true))
                            .tracking(1.5)
                        if revealed && scenePhase == .active {
                            if s.me?.gm==true{
                                Panel{
                                    PanelTitle(title:"GM専用",symbol:"lock.shield.fill")
                                    if s.phase=="night" && !s.pendingNightNames.isEmpty {Text("未入力："+s.pendingNightNames.joined(separator:"・")).font(.subheadline).foregroundStyle(NightTheme.gold)}
                                    VStack(spacing:0){
                                        let players=s.players.filter{!$0.gm}
                                        ForEach(players){p in
                                            HStack{
                                                Text(p.name)
                                                Spacer()
                                                if let r=p.role.flatMap(Role.init(rawValue:)){
                                                    NightLabel(r.title,systemImage:r.symbol).font(.subheadline).foregroundStyle(r.color)
                                                }else{
                                                    Text("未配布").font(.subheadline).foregroundStyle(.secondary)
                                                }
                                            }.padding(.vertical,7)
                                            if p.id != players.last?.id{Divider().opacity(0.24)}
                                        }
                                    }
                                }
                            }
                            else if let role=s.myRole.flatMap(Role.init(rawValue:)){
                                RoleCard(role:role)
                                if !s.wolfNames.isEmpty{
                                    Panel(accent:NightTheme.red){
                                        PanelTitle(title:"人狼の仲間",symbol:"pawprint.fill",tint:NightTheme.red)
                                        Text(s.wolfNames.joined(separator:"・")).font(.body.weight(.medium))
                                    }
                                }
                            }
                            else{
                                Panel{
                                    Text("役職はまだ配られていません。").foregroundStyle(.secondary)
                                }
                            }
                            if !s.infos.isEmpty{
                                Panel{
                                    PanelTitle(title:"あなたへの結果",symbol:"eye.fill")
                                    VStack(alignment:.leading,spacing:6){
                                        ForEach(Array(s.infos.enumerated()),id:\.offset){_,info in
                                            Text(info).foregroundStyle(NightTheme.gold)
                                        }
                                    }
                                }
                            }
                            if s.canAct && !s.paused {
                                Panel{
                                    PanelTitle(title:actionTitle(s),symbol:"moon.stars.fill")
                                    if s.acted{
                                        NightLabel("行動を受け付けました。",systemImage:"checkmark.circle.fill").foregroundStyle(NightTheme.gold)
                                    }else{
                                        NightTargetList(players:s.players.filter{s.targets.contains($0.id)},selection:$target)
                                        if !target.isEmpty{Text("対象：\(s.name(target))").font(.title3.bold()).accessibilityAddTraits(.updatesFrequently)}
                                        Button{confirm=true}label:{Text("この相手に決定").frame(maxWidth:.infinity)}.buttonStyle(NightActionButtonStyle()).buttonBorderShape(.capsule).disabled(target.isEmpty)
                                    }
                                }
                            }
                            if ScreenRules.showsNightSuspicion(online:store.online,phase:s.phase,role:s.myRole,alive:s.me?.alive==true,gm:s.me?.gm==true,paused:s.paused){
                                NightSuspicionView(s:s,chosen:$suspicion)
                            }
                            if !store.online && s.canVote{VotePanelLocal(s:s)}
                            if store.online && s.myRole=="wolf" && s.phase=="night" {
                                Button("人狼会議へ"){revealed=false;dismiss();onChat()}.buttonStyle(NightActionButtonStyle())
                            }
                            Button{revealed=false;onFinish();dismiss()}label:{
                                NightLabel(store.online ? "隠して戻る" : "隠して次の人へ",systemImage:"eye.slash.fill").frame(maxWidth:.infinity).padding(.vertical,4)
                            }.buttonStyle(NightActionButtonStyle()).buttonBorderShape(.capsule).controlSize(.large)
                            .disabled(!s.paused && ((s.canAct && !s.acted) || (s.canVote && !s.voted)))
                        }else{
                            Panel{
                                ThemedIcon(name:"lock.shield.fill",size:64)
                                    .foregroundStyle(NightTheme.gold)
                                    .shadow(color:NightTheme.gold.opacity(0.25),radius:16)
                                    .frame(maxWidth:.infinity)
                                    .padding(.top,8)
                                Text("\(s.name(personID))さん本人ですか？")
                                    .font(NightType.heading(.headline))
                                    .frame(maxWidth:.infinity)
                                Text("周囲に画面を見せずに開いてください。")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .frame(maxWidth:.infinity)
                                Button{revealed=true}label:{
                                    Text("私は"+s.name(personID)+"です").frame(maxWidth:.infinity).padding(.vertical,4)
                                }
                                .buttonStyle(NightActionButtonStyle())
                                .buttonBorderShape(.capsule)
                                .padding(.top,4)
                            }
                        }
                    }
                }.padding(20).frame(maxWidth:600)
            }
            .frame(maxWidth:.infinity)
            .scrollContentBackground(.hidden)
            .background{SceneBackground(phase:s?.phase ?? "night",kind:.hall,dim:0.72)}
            .navigationTitle("秘密の情報")
            .navigationBarTitleDisplayModeCompat()
            .toolbar{Button("閉じる"){revealed=false;dismiss()}}
        }
        .confirmationDialog(s.map{"\($0.name(target))を対象にしますか？"} ?? "確認",isPresented:$confirm,titleVisibility:.visible){Button("確定する"){store.send("night",target:target,as:store.online ? nil : personID);target=""};Button("キャンセル",role:.cancel){}}
        .onChange(of:scenePhase){_,p in if p != .active{revealed=false;confirm=false}}
        .gameTimeAnnouncement()
        .onChange(of:store.snapshot?.phase){_,_ in target="";confirm=false;revealed=false}
    }
    private func actionTitle(_ s:Snapshot)->String {switch s.myRole{case "seer":"占う相手を選ぶ";case "knight":"護衛する相手を選ぶ";default:"襲撃する相手を選ぶ"}}
}
struct VotePanelLocal:View {
    let s:Snapshot
    @EnvironmentObject var store:GameStore
    @State private var target=""
    @State private var confirm=false
    var body:some View{
        Panel{
            PanelTitle(title:"投票",symbol:"checkmark.seal.fill")
            if s.voted{
                NightLabel("投票済みです。",systemImage:"checkmark.circle.fill").foregroundStyle(NightTheme.gold)
            }else{
                Picker("投票先",selection:$target){Text("選んでください").tag("");ForEach(s.players.filter{s.targets.contains($0.id)}){Text($0.name).tag($0.id)}}
                if !target.isEmpty{Text("投票先：\(s.name(target))").font(NightType.heading(.headline)).foregroundStyle(NightTheme.gold)}
                Button{confirm=true}label:{Text("投票を確定").frame(maxWidth:.infinity)}.buttonStyle(NightActionButtonStyle()).buttonBorderShape(.capsule).disabled(target.isEmpty)
            }
        }
        .confirmationDialog("\(s.name(target))に投票しますか？",isPresented:$confirm,titleVisibility:.visible){Button("確定"){store.send("vote",target:target,as:s.meID);target=""};Button("キャンセル",role:.cancel){}}
    }
}
struct ChatView:View {
    let s:Snapshot
    @EnvironmentObject var store:GameStore
    @State private var channel="public"
    @State private var target=""
    @State private var drafts:[String:String]=[:]
    @State private var pendingDraftKey:String?
    private let quickReplies=["誰を襲撃しますか？","この方針に賛成です","別の候補を考えたいです","占い師を名乗ります","霊媒師を名乗ります","潜伏します"]
    private var draftKey:String {channel+"."+(channel=="gm" ? target : "")}
    private var text:String {drafts[draftKey] ?? ""}
    private var draftBinding:Binding<String>{Binding(get:{drafts[draftKey] ?? ""},set:{drafts[draftKey]=$0})}
    private var canSend:Bool {
        if channel=="wolves"{return s.myRole=="wolf" && s.me?.alive==true && s.phase=="night"}
        if channel=="gm"{return s.config.gm}
        return s.phase=="lobby" || s.phase=="ended" || (s.me?.alive==true && s.phase != "night")
    }
    var body:some View{
        VStack(spacing:0){
            if store.online{
                VStack(spacing:10){
                    Picker("送信先",selection:$channel){
                        Text("全体").tag("public")
                        if s.myRole=="wolf"{Text("人狼会議").tag("wolves")}
                        if s.config.gm{Text("GM個別").tag("gm")}
                    }
                    .pickerStyle(.segmented)
                    if channel=="gm"&&s.me?.gm==true{
                        Picker("相手",selection:$target){
                            Text("選んでください").tag("")
                            ForEach(s.players.filter{!$0.gm && !$0.left}){Text($0.name).tag($0.id)}
                        }
                        .padding(.horizontal,12).padding(.vertical,6)
                        .background(NightTheme.panel.opacity(0.7),in:RoundedRectangle(cornerRadius:12))
                    }
                }
                .padding(.horizontal,16).padding(.top,12).padding(.bottom,8)

                ScrollViewReader{proxy in
                    ScrollView{
                        LazyVStack(alignment:.leading,spacing:12){
                            let visible=s.messages.filter{$0.channel==channel && (channel != "gm" || s.me?.gm != true || $0.sender==target || $0.to==target)}
                            if visible.isEmpty{
                                VStack(spacing:12){
                                    ThemedIcon(name:"bubble.left.and.text.bubble.right",size:52)
                                        .foregroundStyle(NightTheme.gold.opacity(0.65))
                                    Text("まだメッセージはありません")
                                        .font(NightType.heading(.subheadline))
                                        .foregroundStyle(.secondary)
                                }
                                .frame(maxWidth:.infinity)
                                .padding(.top,72)
                            }
                            ForEach(visible){m in ChatBubble(message:m,mine:m.sender==s.meID,channel:channel).id(m.id)}
                        }.padding(.horizontal,16).padding(.vertical,14)
                    }
                    .scrollContentBackground(.hidden)
                    .onChange(of:s.messages.count){_,_ in if let id=s.messages.last?.id{proxy.scrollTo(id,anchor:.bottom)}}
                }

                if !canSend{
                    NightLabel(
                        channel=="wolves" ? (s.me?.alive==false ? "脱落後は閲覧のみです。" : "人狼会議への送信は夜のみです。") : "夜・脱落後は全体に送信できません。",
                        systemImage:"lock"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal,14).padding(.vertical,8)
                    .frame(maxWidth:.infinity)
                    .background(NightTheme.ink.opacity(0.45))
                }
                if channel=="wolves" {
                    VStack(alignment:.leading,spacing:6){
                        Text("定型文").font(.caption.weight(.medium)).foregroundStyle(.secondary).padding(.horizontal,16)
                        ScrollView(.horizontal,showsIndicators:false){
                            HStack(spacing:8){
                                ForEach(quickReplies,id:\.self){phrase in
                                    Button(phrase){store.error=nil;store.send("chat",text:phrase,channel:"wolves")}
                                        .font(.subheadline)
                                        .buttonStyle(NightActionButtonStyle(secondary:true))
                                        .buttonBorderShape(.capsule)
                                        .disabled(!canSend||store.busy)
                                }
                            }.padding(.horizontal,16)
                        }
                    }.padding(.vertical,8).background(NightTheme.ink.opacity(0.35))
                }
                HStack(alignment:.bottom,spacing:10){
                    TextField(canSend ? "メッセージ" : "閲覧のみ",text:draftBinding,axis:.vertical)
                        .lineLimit(1...4)
                        .padding(.horizontal,14).padding(.vertical,10)
                        .background(NightTheme.panel.opacity(0.78),in:RoundedRectangle(cornerRadius:20))
                        .overlay(RoundedRectangle(cornerRadius:20).stroke(.white.opacity(0.12),lineWidth:0.8))
                        .disabled(!canSend||store.busy)
                    Button{
                        store.error=nil
                        pendingDraftKey=draftKey
                        store.send("chat",target:target.isEmpty ? nil : target,text:text,channel:channel)
                    }label:{
                        ThemedIcon(name:"arrow.up.circle.fill")
                            .font(.system(size:34))
                            .accessibilityLabel("送信")
                    }
                    .disabled(!canSend||text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty||text.count>1000||store.busy||(channel=="gm"&&s.me?.gm==true&&target.isEmpty))
                }
                .padding(.horizontal,16).padding(.vertical,10)
                .background(NightTheme.ink.opacity(0.62))
                .overlay(alignment:.top){Divider().opacity(0.35)}
            }else{
                // Shared single-device mode never shows chat; GameScreen hides the tab. Kept as a safe fallback.
                ContentUnavailableView{NightLabel("1台モードではチャットを使いません",systemImage:"bubble.left")}description:{Text("会話は対面で行ってください。")}
            }
        }
        .background{SceneBackground(phase:s.phase,kind:.hall,dim:0.74)}
        .navigationTitle("チャット")
        .navigationBarTitleDisplayModeCompat()
        .onAppear{channel=ChatRoute.defaultChannel(phase:s.phase,role:s.myRole)}
        .onChange(of:s.phase){_,_ in channel=ChatRoute.defaultChannel(phase:s.phase,role:s.myRole)}
        .onChange(of:s.myRole){_,_ in channel=ChatRoute.defaultChannel(phase:s.phase,role:s.myRole)}
        .onChange(of:store.busy){_,v in if !v,let key=pendingDraftKey {if store.error==nil{drafts[key]=""};pendingDraftKey=nil}}
    }
}
/// One chat message. Styling is identical for every channel so a glance does not reveal a wolf meeting.
struct ChatBubble:View {
    let message:Message
    let mine:Bool
    let channel:String
    var body:some View {
        HStack{
            if mine{Spacer(minLength:40)}
            VStack(alignment:mine ? .trailing : .leading,spacing:4){
                HStack(spacing:6){
                    Text(message.senderName).font(.caption.bold()).foregroundStyle(NightTheme.gold)
                    Text(Date(timeIntervalSince1970:message.time/1000),style:.time).font(.caption2).foregroundStyle(.secondary)
                }
                Text(message.text).textSelection(.enabled).padding(.horizontal,14).padding(.vertical,10)
                    .background(mine ? NightTheme.gold.opacity(0.20) : NightTheme.panel.opacity(0.86),in:RoundedRectangle(cornerRadius:16))
                    .overlay(RoundedRectangle(cornerRadius:16).stroke(mine ? NightTheme.gold.opacity(0.38) : .white.opacity(0.10),lineWidth:0.8))
            }
            if !mine{Spacer(minLength:40)}
        }.accessibilityElement(children:.combine)
    }
}
/// A compact worksheet. Names stay fixed; every comment is edited in place.
struct NotesView:View {
    let s:Snapshot
    @AppStorage private var text:String
    @AppStorage private var rowsData:Data
    @State private var rows:[String:NoteEntry]=[:]
    @FocusState private var focusedComment:String?
    private let rowHeight:CGFloat=56
    init(s:Snapshot){self.s=s;let suffix=s.code+"."+(s.code.hasPrefix("LOCAL-") ? "shared" : s.meID);_text=AppStorage(wrappedValue:"","notes."+suffix);_rowsData=AppStorage(wrappedValue:Data(),"rows."+suffix)}
    private var players:[Player]{s.players.filter{!$0.gm}}
    var body:some View{
        GeometryReader{geometry in
            let commentWidth:CGFloat=geometry.size.width>600 ? max(180,geometry.size.width-32-496) : 240
            ScrollView{
                VStack(alignment:.leading,spacing:10){
                    HStack(spacing:6){
                        ThemedIcon(name:"lock.fill",size:18)
                        Text(s.code.hasPrefix("LOCAL-") ? "この端末を使う全員に見えます" : "自分の端末だけに保存")
                        Spacer()
                        Text("横にスワイプ →")
                    }.font(.caption2).foregroundStyle(.secondary)
                    HStack(alignment:.top,spacing:0){
                        VStack(spacing:0){
                            Text("参加者").font(.caption.weight(.medium)).foregroundStyle(NightTheme.gold).frame(width:88,height:36,alignment:.leading)
                            ForEach(players){p in
                                VStack(alignment:.leading,spacing:2){
                                    Text(p.name).font(.subheadline.weight(.medium)).lineLimit(2)
                                    if !p.alive{Text("脱落").font(.caption2).foregroundStyle(.secondary)}
                                }.frame(width:80,height:rowHeight,alignment:.leading).padding(.trailing,8)
                                    .background(NightTheme.panel.opacity(0.94))
                                    .overlay(alignment:.bottom){Divider().opacity(0.3)}
                            }
                        }.padding(.leading,8).background(NightTheme.panel.opacity(0.95)).zIndex(1)
                        ScrollView(.horizontal){
                            VStack(spacing:0){
                                HStack(spacing:0){
                                    heading("役職予想",80);heading("怪しさ",88);heading("CO",80)
                                    heading("受けた判定",88);heading("投票候補",72);heading("コメント",commentWidth)
                                }.frame(height:36).background(NightTheme.panel)
                                ForEach(players){p in
                                    HStack(spacing:0){
                                        cellMenu(p.id,\.roleGuess,options:["未設定"]+Role.allCases.map(\.title),width:80,label:"役職予想")
                                        cellMenu(p.id,\.suspicion,options:["未設定","人間寄り","保留","人狼寄り"],width:88,label:"怪しさ",color:impressionColor(rows[p.id]?.suspicion))
                                        cellMenu(p.id,\.claim,options:["未設定"]+Role.allCases.map(\.title),width:80,label:"CO")
                                        cellMenu(p.id,\.judgment,options:["未設定","人間","人狼","判定が割れた"],width:88,label:"受けた判定")
                                        cellMenu(p.id,\.voteIntent,options:["未設定","候補","保留","対象外"],width:72,label:"投票候補")
                                        TextField("発言・根拠・判定の出典",text:binding(p.id,\.reason),axis:.vertical)
                                            .font(NightType.ui(.subheadline)).lineLimit(2).textFieldStyle(.plain)
                                            .focused($focusedComment,equals:p.id)
                                            .padding(.horizontal,10).frame(width:commentWidth,height:rowHeight)
                                            .background(focusedComment==p.id ? NightTheme.gold.opacity(0.12) : .white.opacity(0.025))
                                            .overlay(alignment:.leading){Divider().opacity(0.3)}
                                            .accessibilityLabel(p.name+"のコメント")
                                    }.background(NightTheme.panel.opacity(0.76))
                                        .overlay(alignment:.bottom){Divider().opacity(0.3)}
                                }
                            }
                        }.scrollIndicators(.visible)
                    }.clipShape(RoundedRectangle(cornerRadius:12))
                        .overlay(RoundedRectangle(cornerRadius:12).stroke(NightTheme.gold.opacity(0.18),lineWidth:0.8))
                    Text("予想や会話の記録です。秘密の役職・結果とは連動しません。")
                        .font(.caption2).foregroundStyle(.secondary)
                    Text("全体のコメント").font(NightType.heading(.subheadline)).foregroundStyle(NightTheme.gold)
                    TextField("全体の気づきを書く",text:$text,axis:.vertical)
                        .font(NightType.ui(.body)).lineLimit(2...6).padding(12)
                        .background(NightTheme.panel.opacity(0.8),in:RoundedRectangle(cornerRadius:12))
                }.padding(.horizontal,12).padding(.vertical,10)
            }.scrollDismissesKeyboard(.interactively)
        }
        .background{SceneBackground(phase:"night",kind:.notes,dim:0.48)}
        .navigationTitle("メモ").navigationBarTitleDisplayModeCompat()
        .onAppear{
            rows=(try? JSONDecoder().decode([String:NoteEntry].self,from:rowsData)) ?? [:]
            for id in Array(rows.keys){rows[id]?.migrateSourceToComment()}
            rowsData=(try? JSONEncoder().encode(rows)) ?? Data()
        }
        .toolbar{ToolbarItemGroup(placement:.keyboard){Spacer();Button("入力を終える"){focusedComment=nil}}}
    }
    private func heading(_ title:String,_ width:CGFloat)->some View {Text(title).font(.caption.weight(.medium)).foregroundStyle(NightTheme.gold).frame(width:width)}
    private func cellMenu(_ id:String,_ keyPath:WritableKeyPath<NoteEntry,String>,options:[String],width:CGFloat,label:String,color:Color=NightTheme.gold)->some View {
        let value=binding(id,keyPath)
        return Menu{
            Picker(label,selection:value){ForEach(options,id:\.self){Text($0).tag($0)}}
        }label:{
            Text(value.wrappedValue=="未設定" ? "選ぶ" : value.wrappedValue)
                .font(.subheadline).foregroundStyle(value.wrappedValue=="未設定" ? .secondary : color)
                .frame(width:width,height:rowHeight).contentShape(Rectangle())
                .overlay(alignment:.leading){Divider().opacity(0.25)}
        }.buttonStyle(.plain).accessibilityLabel(s.name(id)+"の"+label).accessibilityValue(value.wrappedValue)
    }
    private func impressionColor(_ v:String?)->Color {switch v{case "人間寄り":NightTheme.gold;case "人狼寄り":NightTheme.red;default:.gray}}
    private func binding(_ id:String,_ keyPath:WritableKeyPath<NoteEntry,String>)->Binding<String>{Binding(get:{(rows[id] ?? NoteEntry())[keyPath:keyPath]},set:{value in var n=rows[id] ?? NoteEntry();n[keyPath:keyPath]=value;rows[id]=n;rowsData=(try? JSONEncoder().encode(rows)) ?? Data()})}
}
