import SwiftUI
import Combine
import CoreGraphics

struct Food: Identifiable {
    let id = UUID()
    var pos: CGPoint
}

struct ContentView: View {
    @State private var fishPos = CGPoint(x: 200, y: 400)
    @State private var fishScale: CGFloat = 1.0
    @State private var screenSize: CGSize = .zero
    
    @State private var foods: [Food] = []
    
    @State private var isFeeding = false
    @State private var feedPoint: CGPoint? = nil
    
    @State private var totalEaten = 0
    @State private var stomachCount = 0
    @State private var gameOver = false
    @State private var boomScale: CGFloat = 0.1
    @State private var boomOpacity: Double = 0.0
    
    @State private var shakeFlag = false
    
    @State private var rot: Angle = .zero        // 手势当前旋转
    @State private var rotAccum: Angle = .zero
    
    let stomachLimit = 30
    let warnRatio: Double = 0.8
    let scalePerFood: CGFloat = 0.04
    let digestInterval: TimeInterval = 3.0
    
    
    
    private let moveTimer  = Timer.publish(every: 0.05, on: .main, in: .common).autoconnect()
    private let feedTimer  = Timer.publish(every: 0.08, on: .main, in: .common).autoconnect()
    private let digestTimer = Timer.publish(every: 3.0,  on: .main, in: .common).autoconnect()

    var isWarning: Bool {
        !gameOver && Double(stomachCount) >= warnRatio * Double(stomachLimit)
    }
    
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.blue.opacity(0.2).ignoresSafeArea()
                
                VStack(spacing: 6) {
                    Text("total eaten：\(totalEaten)")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                    Text("stomach limit：\(stomachCount) / \(stomachLimit)")
                        .font(.system(size: 16, weight: .medium, design: .rounded))
                        .foregroundColor(isWarning ? .red : .secondary)
                    Spacer()
                }
                .padding(.top, 16)
                
                let baseAngle   = rotAccum + rot
                let warnShake   = isWarning ? Angle(degrees: (shakeFlag ? 4 : -4)) : .zero
                let deathAngle  = gameOver ? Angle(degrees: 180) : .zero
                
                Image(systemName: "fish.fill")
                    .font(.system(size: 80, weight: .regular))
                    .foregroundColor(isWarning ? .red : .blue)
                    .scaleEffect(fishScale * (isWarning ? 1.02 : 1.0))
                    .rotationEffect(baseAngle + warnShake + deathAngle)
                    .position(fishPos)
                    .animation(.easeInOut(duration: 0.22), value: fishPos)
                    .animation(.easeInOut(duration: 0.22), value: fishScale)
                    .animation(.easeInOut(duration: 0.28), value: gameOver)
                    .animation(.easeInOut(duration: 0.12), value: isWarning)
                    .onChange(of: isWarning) { newValue in
                        if newValue {
                            withAnimation(.easeInOut(duration: 0.08).repeatForever(autoreverses: true)) {
                                shakeFlag.toggle()
                            }
                        } else {
                            shakeFlag = false
                        }
                    }
                
                ForEach(foods) { f in
                    Circle()
                        .fill(.orange)
                        .frame(width: 10, height: 10)
                        .position(f.pos)
                }
                
                if gameOver {
                    Color.red.opacity(0.40).ignoresSafeArea()
                    
                    Text("💥")
                        .font(.system(size: 160))
                        .scaleEffect(boomScale)
                        .opacity(boomOpacity)
                        .onAppear {
                            boomScale = 0.1; boomOpacity = 0
                            withAnimation(.easeOut(duration: 0.6)) {
                                boomScale = 3.0; boomOpacity = 1
                            }
                            withAnimation(.easeInOut(duration: 0.4).delay(0.3)) {
                                boomScale = 1.0
                            }
                        }
                    
                    VStack(spacing: 12) {
                        Text("you feed to much!")
                            .font(.system(size: 28, weight: .semibold, design: .rounded))
                            .foregroundColor(.red)
                        Text("total eaten: \(totalEaten) ")
                            .font(.system(size: 22, weight: .medium, design: .rounded))
                        
                        Button {
                            restart()
                        } label: {
                            Text("restart")
                                .font(.system(size: 20, weight: .bold))
                                .padding(.horizontal, 20)
                                .padding(.vertical, 10)
                                .background(.ultraThinMaterial, in: Capsule())
                        }
                        .padding(.top, 6)
                    }
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 80)
                }
            }
            .onAppear {
                screenSize = geo.size
                fishPos = CGPoint(x: screenSize.width/2, y: screenSize.height/2)
            }
            
            .onReceive(moveTimer) { _ in
                guard !gameOver else { return }
                moveFish()
            }
            
            .onReceive(feedTimer) { _ in
                guard !gameOver, isFeeding, let p = feedPoint else { return }
                let jitter = CGPoint(x: p.x + CGFloat.random(in: -12...12),
                                     y: p.y + CGFloat.random(in: -12...12))
                foods.append(Food(pos: jitter))
            }
            
            .onReceive(digestTimer) { _ in
                guard !gameOver else { return }
                if stomachCount > 0 {
                    stomachCount -= 1
                    withAnimation(.easeInOut(duration: 0.2)) {
                        fishScale = max(1.0, fishScale - scalePerFood)
                    }
                }
            }
            
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onEnded { v in
                        guard !gameOver else { return }
                        foods.append(Food(pos: v.location))
                    }
            )
            
            .onLongPressGesture(minimumDuration: 0.2, maximumDistance: .infinity,
                                pressing: { pressing in
                                    guard !gameOver else { return }
                                    isFeeding = pressing
                                    if !pressing { feedPoint = nil }
                                }, perform: { })
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { v in
                        guard !gameOver else { return }
                        if isFeeding { feedPoint = v.location }
                    }
                    .onEnded { _ in feedPoint = nil }
            )
            .simultaneousGesture(
                RotationGesture()
                    .onChanged { value in
                        rot = value
                    }
                    .onEnded { _ in
                        rotAccum += rot
                        rot = .zero
                    }
            )

        }
    }
    
    private func moveFish() {
        guard !foods.isEmpty else {
            let dx = CGFloat.random(in: -10...10)
            let dy = CGFloat.random(in: -10...10)
            fishPos.x = max(20, min(screenSize.width - 20, fishPos.x + dx))
            fishPos.y = max(100, min(screenSize.height - 80, fishPos.y + dy))
            return
        }
        
        if let target = foods.min(by: { dist(fishPos, $0.pos) < dist(fishPos, $1.pos) }) {
            let dx = target.pos.x - fishPos.x
            let dy = target.pos.y - fishPos.y
            let d = max(1, sqrt(dx*dx + dy*dy))
            
            if d < 16 {
                foods.removeAll { $0.id == target.id }
                eatOne()
            } else {
                let step: CGFloat = 2.2
                fishPos.x += step * dx / d
                fishPos.y += step * dy / d
            }
        }
    }
    
    private func eatOne() {
        totalEaten += 1
        stomachCount += 1
        withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) {
            fishScale += scalePerFood
        }
        if stomachCount > stomachLimit {
            triggerGameOver()
        }
    }
    
    private func triggerGameOver() {
        gameOver = true
        isFeeding = false
        feedPoint = nil
        shakeFlag = false
    }
    
    private func restart() {
        foods.removeAll()
        totalEaten = 0
        stomachCount = 0
        fishScale = 1.0
        gameOver = false
        boomScale = 0.1
        boomOpacity = 0
        shakeFlag = false
        fishPos = CGPoint(x: screenSize.width/2, y: screenSize.height/2)
        rot = .zero
        rotAccum = .zero
    }
    
    private func dist(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        sqrt(pow(a.x - b.x, 2) + pow(a.y - b.y, 2))
    }
}

#Preview {
    ContentView()
}
