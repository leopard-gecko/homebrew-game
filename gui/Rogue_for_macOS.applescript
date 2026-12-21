use AppleScript version "2.4"
use scripting additions
use framework "Cocoa"

property suiteName : "com.leopard.rogue"
property lightImageName : "image_light.png"
property darkImageName : "image_dark.png"

property roguepath : ""
property appBundlePath : ""
property rogueopts : ""
-- ログインシェルから取得する外部ROGUEOPTS。起動時はGUI初期値に反映し、ゲーム開始直前は未対応項目だけ更新する。
property externalRogueOpts : ""
property externalRogueOptsSource : ""
property externallyEditedVersions : {}
-- 差分保存: 読み込み時の設定と比較し、実際に変更されたキーだけを書き込む。
property loadedVersionForSave : ""
property loadedVersionValues : {}
property sharedValuesForSave : {}
-- CRT表示はゲームルールと独立し、3.4・3.6・Clone IIでバージョン別に保存する。

-- CUI版と同じ選択肢を表示する追加オプション設定シート（保存はOK時のみ）。
property allOptionsSheet : missing value
property allOptionsRows : {}
property allOptionsResetPending : false
property allOptionsResetNotice : missing value
property allOptionsResetBaseline : {}
-- 「file」だけはCUIと同じ標準／個別指定の二択＋入力ダイアログ。
property allOptionsPendingFileValue : ""
property allOptionsFileControl : missing value
property allOptionsFileEditButton : missing value
property allOptionsFilePreviousMode : "inherit"

property execName : "rogue"
property saveFileName : "rogue.save"

global myterminaldisplay
global gamemode, myname, mycolor, myterse, mypassgo, myjump, myaskme, mymapchars, mymonster, mycommands, mymacro, myfruit, myfont, mylanguage, mygameversion, mywizardmode

property opcolor : ""
property opterse : ""
property oppassgo : ""
property opjump : ""
property opaskme : ""
property opmapchars : ""
property opmonster : ""
property opcommands : ""
property opmacro : ""

property quitTerminal : "ROGUEOPTS='' ; export ROGUEOPTS ; nohup /usr/bin/osascript -e 'delay 0.4' -e 'set targetTitle to (system attribute \"ROGUE_TERMINAL_TITLE\")' -e 'set hadWindows to (system attribute \"ROGUE_TERMINAL_HAD_WINDOWS\")' -e 'tell application \"Terminal\"' -e 'set targetWindow to missing value' -e 'repeat with w in windows' -e 'try' -e 'if (custom title of w as string) is targetTitle then' -e 'set targetWindow to w' -e 'exit repeat' -e 'end if' -e 'end try' -e 'end repeat' -e 'if targetWindow is not missing value then' -e 'try' -e 'set clean commands of current settings of targetWindow to {\"osascript\", \"bash\"}' -e 'end try' -e 'close targetWindow without saving' -e 'end if' -e 'delay 0.4' -e 'if hadWindows is \"0\" then quit' -e 'end tell' >/dev/null 2>&1 & exit"
property nohistory : "export HISTSIZE=0;"
property compactLayout : false
property forceCompactLayout : false

global mainWindow, allOptionsButton
global greetingLabel, rogueVersionLabel, modeTitleLabel, startButton, resumeButton, scoreButton, tombstoneButton, webButton, wizardButton
global versionPopup, languagePopup, modePopup, terminalDisplayPopup, colorPopup, tersePopup, passgoPopup, jumpPopup, askmePopup, mapcharsPopup, monsterPopup, commandsPopup, macroField, fontPopup
global nameField, fruitField, nameResetButton, fruitResetButton
global versionBox, modeBox, nameLabel, fruitLabel, languageLabel, fontLabel, terminalDisplayLabel, colorLabel, passgoLabel, terseLabel, jumpLabel, askmeLabel, mapcharsLabel, monsterLabel, commandsLabel, macroLabel

on run
	current application's NSApp's setActivationPolicy:(current application's NSApplicationActivationPolicyRegular)
	activate
	
	set gamemode to my readDefaults("Savedgamemode", "モダン")
	set myname to my readDefaults("Savedmyname", "")
	set mycolor to my readDefaults("Savedmycolor", "カラー")
	set myterse to my readDefaults("Savedmyterse", "ふつう")
	set mypassgo to my readDefaults("Savedmypassgo", "止まらない")
	set myjump to my readDefaults("Savedmyjump", "True")
	set myaskme to my readDefaults("Savedmyaskme", "False")
	set mymapchars to my readDefaults("Savedmymapchars", "拡張")
	set mymonster to my readDefaults("Savedmymonster", "5.4")
	set mycommands to my readDefaults("Savedmycommands", "5.4風")
	set mymacro to my readDefaults("Savedmymacro", "v")
	set myfruit to my readDefaults("Savedmyfruit", "ネバネバかび")
	set myfont to my readDefaults("Savedmyfont", "おすすめの設定")
	set mylanguage to my readDefaults("Savedmylanguage", "日本語")
	set mygameversion to my readDefaults("Savedmygameversion", "5.4")
	set mywizardmode to my readDefaults("Savedmywizardmode", "off")
	set myterminaldisplay to "normal"
	
	my normalizeSavedSettings()
	my applyLanguageSettings()
	my applyGameVersionSettings()
	-- Finder起動でもログインシェルの初期化設定を取り込み、GUIの初期値に反映する。
	set externallyEditedVersions to {}
	set externalRogueOpts to my readExternalRogueOpts()
	my loadVersionSettings(mygameversion)
	my applyGameVersionSettings()
	my syncFruitForLanguage()
	-- name / fruitは全バージョン共通なので初回のみ取り込む。
	my applyExternalSharedRogueOpts()
	
	-- The application bundle is distinct from the directory containing the games.
	-- Keep both paths shell-quoted because the application can be installed in a path with spaces.
	set bundleRoot to POSIX path of (path to me)
	set appBundlePath to quoted form of bundleRoot
	set roguepath to quoted form of (bundleRoot & "Contents/MacOS/bin")
	if myname is "" then
		set myname to do shell script "finger $(whoami) | grep Name | awk -F'Name: ' '{print $2}'"
	end if
	-- 外部ROGUEOPTSから読み込んだ値は、変更操作があるまで保存しない。
	set sharedValuesForSave to my sharedSettingsValues()
	
	set mainWindow to missing value
	my performSelectorOnMainThread:"createWindow:" withObject:(missing value) waitUntilDone:true
end run

on normalizeSavedSettings()
	-- 旧バージョン名の保存値を新名称へ移行する。
	if mygameversion is "DOS 1.48風" then
		set mygameversion to "DOS Tribute"
		my writeDefaults("Savedmygameversion", mygameversion)
	end if
	
	if mycolor is "jRogueのカラー" then
		set mycolor to "カラー"
		my writeDefaults("Savedmycolor", mycolor)
	else if mycolor is "PC-8801/9801風のカラー" then
		set mycolor to "カラー"
		my writeDefaults("Savedmycolor", mycolor)
	else if mycolor is not "カラー" and mycolor is not "モノクロ" then
		set mycolor to "カラー"
		my writeDefaults("Savedmycolor", mycolor)
	end if
	
	if mywizardmode is not "on" then
		set mywizardmode to "off"
	end if
	
	if mywizardmode is "on" then
		if mygameversion is not "5.4" and mygameversion is not "Hybrid" and mygameversion is not "Clone III" and mygameversion is not "DOS Tribute" and mygameversion is not "3.6" and mygameversion is not "5.2" and mygameversion is not "3.4" and mygameversion is not "5.3" and mygameversion is not "Clone II" and mygameversion is not "クローン２" then
			set mygameversion to "5.4"
			my writeDefaults("Savedmygameversion", mygameversion)
		end if
	else
		if mygameversion is not "5.4" and mygameversion is not "Clone III" and mygameversion is not "DOS Tribute" and mygameversion is not "3.6" and mygameversion is not "5.2" and mygameversion is not "3.4" then
			set mygameversion to "5.4"
			my writeDefaults("Savedmygameversion", mygameversion)
		end if
	end if
	
	if mygameversion is "Hybrid" then
		if gamemode is "モダン" then
			set gamemode to "5.4"
		else if gamemode is "クラシック" then
			set gamemode to "細かく設定"
		else if gamemode is not "5.4" and gamemode is not "5.2" and gamemode is not "DOS 1.48" and gamemode is not "細かく設定" then
			set gamemode to "5.4"
		end if
	else
		if gamemode is not "モダン" and gamemode is not "クラシック" and gamemode is not "細かく設定" then
			set gamemode to "モダン"
		end if
	end if
	
	if myjump is not "False" then
		set myjump to "True"
	end if
	if myaskme is not "False" then
		set myaskme to "True"
	end if
	
	if mymapchars is not "基本" then
		set mymapchars to "拡張"
	end if
	
	if mymonster is not "5.4" and mymonster is not "5.2" and mymonster is not "DOS 1.48" then
		set mymonster to "5.4"
	end if
	
	if mycommands is not "DOS 1.48風" then
		set mycommands to "5.4風"
	end if
end normalizeSavedSettings

on applyLanguageSettings()
	if mylanguage is not "English" then
		set mylanguage to "日本語"
	end if
end applyLanguageSettings

on applyGameVersionSettings()
	if mywizardmode is not "on" then
		if mygameversion is not "5.4" and mygameversion is not "Clone III" and mygameversion is not "DOS Tribute" and mygameversion is not "3.6" and mygameversion is not "5.2" and mygameversion is not "3.4" then
			set mygameversion to "5.4"
		end if
	end if
	
	if mygameversion is "Hybrid" then
		set execName to "roguehe"
		set saveFileName to "roguehe.save"
	else if mygameversion is "Clone III" then
		set execName to "rogue-c3"
		set saveFileName to "rogue-c3.save"
	else if mygameversion is "DOS Tribute" then
		set execName to "rogue-dos"
		set saveFileName to "rogue-dos.save"
	else if mygameversion is "3.6" then
		set execName to "rogue36"
		set saveFileName to "rogue36.save"
	else if mygameversion is "3.4" then
		set execName to "rogue34"
		set saveFileName to "rogue34.save"
	else if mygameversion is "5.3" then
		set execName to "rogue53"
		set saveFileName to "rogue53.save"
	else if mygameversion is "5.2" then
		set execName to "rogue52"
		set saveFileName to "rogue52.save"
	else if mygameversion is "Clone II" then
		set execName to "rogue-c2"
		set saveFileName to "rogue-c2.save"
		if gamemode is "モダン" then
			set gamemode to "クラシック"
		end if
	else if mygameversion is "クローン２" then
		set execName to "roguec2j"
		set saveFileName to "roguec2j.save"
		set mylanguage to "日本語"
	else
		set mygameversion to "5.4"
		-- 5.4通常版は rogue、ランチャーの隠しモードでは rogue54 を使用する。
		-- 5.4 JECではウィザードのセーブを通常版から分け、スコアは共用。
		if mywizardmode is "on" then
			set execName to "rogue54"
			set saveFileName to "rogue-wizard.save"
		else
			set execName to "rogue"
			set saveFileName to "rogue.save"
		end if
	end if
end applyGameVersionSettings

on syncFruitForLanguage()
	if mygameversion is "クローン２" then
		if myfruit is "ネバネバかび" or myfruit is "slime-mold" then
			set myfruit to "こけもも"
			my writeDefaults("Savedmyfruit", myfruit)
		end if
	else if mylanguage is "English" then
		if myfruit is "ネバネバかび" or myfruit is "こけもも" then
			set myfruit to "slime-mold"
			my writeDefaults("Savedmyfruit", myfruit)
		end if
	else
		if myfruit is "slime-mold" or myfruit is "こけもも" then
			set myfruit to "ネバネバかび"
			my writeDefaults("Savedmyfruit", myfruit)
		end if
	end if
end syncFruitForLanguage

on defaultFruitForCurrentLanguage()
	if mygameversion is "クローン２" then
		return "こけもも"
	else if mylanguage is "English" then
		return "slime-mold"
	else
		return "ネバネバかび"
	end if
end defaultFruitForCurrentLanguage

on isClassicOnlyVersion()
	if mygameversion is "Clone II" then
		return true
	else
		return false
	end if
end isClassicOnlyVersion

on isJapaneseOnlyVersion()
	if mygameversion is "クローン２" then
		return true
	else
		return false
	end if
end isJapaneseOnlyVersion

on versionHasColor()
	if mygameversion is "5.4" or mygameversion is "Hybrid" or mygameversion is "Clone III" or mygameversion is "DOS Tribute" or mygameversion is "5.2" or mygameversion is "クローン２" then
		return true
	else
		return false
	end if
end versionHasColor

on versionHasPassgo()
	if mygameversion is "5.4" or mygameversion is "Clone III" or mygameversion is "5.2" or mygameversion is "5.3" or mygameversion is "クローン２" then
		return true
	else
		return false
	end if
end versionHasPassgo

on versionHasTerse()
	if mygameversion is "5.4" or mygameversion is "Hybrid" or mygameversion is "DOS Tribute" or mygameversion is "3.6" or mygameversion is "5.2" or mygameversion is "3.4" or mygameversion is "5.3" then
		return true
	else
		return false
	end if
end versionHasTerse

on versionHasJump()
	if mygameversion is "5.4" or mygameversion is "Clone III" or mygameversion is "3.6" or mygameversion is "3.4" or mygameversion is "5.3" or mygameversion is "Clone II" or mygameversion is "クローン２" then
		return true
	else
		return false
	end if
end versionHasJump


on versionHasAskme()
	if mygameversion is "3.6" or mygameversion is "5.2" or mygameversion is "3.4" then
		return true
	else
		return false
	end if
end versionHasAskme
on versionHasMapChars()
	if mygameversion is "Hybrid" or mygameversion is "DOS Tribute" then
		return true
	else
		return false
	end if
end versionHasMapChars

on versionHasMonster()
	if mygameversion is "Hybrid" then
		return true
	else
		return false
	end if
end versionHasMonster

on versionHasCommands()
	if mygameversion is "DOS Tribute" then
		return true
	else
		return false
	end if
end versionHasCommands

on versionHasMacro()
	if mygameversion is "Hybrid" or mygameversion is "DOS Tribute" then
		return true
	else
		return false
	end if
end versionHasMacro

on localizedVersionItems()
	if mywizardmode is "on" then
		return {"5.4", "Clone III", "DOS Tribute", "5.2", "3.6", "3.4", "Clone II", "クローン２", "Hybrid", "5.3"}
	else
		return {"5.4", "Clone III", "DOS Tribute", "5.2", "3.6", "3.4"}
	end if
end localizedVersionItems

-- ============================================================
-- ウインドウとメニューを作成・管理
-- ============================================================
on createWindow:dummyObject
	set mainMenu to current application's NSApp's mainMenu()
	if mainMenu is not missing value then
		set menuItems to mainMenu's itemArray() as list
		repeat with menuItem in menuItems
			set menuTitle to menuItem's title() as string
			if menuTitle is "ファイル" or menuTitle is "File" then
				if mylanguage is "English" then
					set closeTitle to "Close Window"
				else
					set closeTitle to "ウインドウを閉じる"
				end if
				set closeMenuItem to (current application's NSMenuItem's alloc()'s initWithTitle:closeTitle action:"menuCloseAction:" keyEquivalent:"w")
				(closeMenuItem's setTarget:me)
				((menuItem's submenu())'s addItem:closeMenuItem)
				exit repeat
			end if
		end repeat
	end if
	
	set actionButtonHeight to 32
	
	-- Dockとメニューバーを除いた実際に利用できる画面領域を基準にする。
	set mainScreen to current application's NSScreen's mainScreen()
	set visibleFrame to mainScreen's visibleFrame()
	set visibleWidth to (current application's NSWidth(visibleFrame)) as real
	set visibleHeight to (current application's NSHeight(visibleFrame)) as real
	
	-- 通常／コンパクトの判定は、画像の縦横比を取得したあと、
	-- タイトルバーを含む実際の通常ウインドウサイズを使って行う。
	
	-- レイアウト計算の前に使用画像を読み込み、元画像の縦横比を取得する。
	-- ImageView自体をこの比率に合わせることで、比例縮小時の見えない上下余白をなくす。
	set currentAppearance to current application's NSAppearance's currentAppearance()
	set appearanceName to currentAppearance's |name|() as string
	
	if appearanceName contains "Dark" then
		set selectedImageName to darkImageName
	else
		set selectedImageName to lightImageName
	end if
	
	-- Images live in the Resources directory of the standard .app bundle.
	set MyPath to (POSIX path of (path to me)) & "Contents/Resources/"
	set fullImagePath to MyPath & selectedImageName
	set theImage to current application's NSImage's alloc()'s initWithContentsOfFile:fullImagePath
	
	if theImage is missing value then
		-- 念のためのフォールバック。通常はここには入らない。
		set imageNaturalWidth to 16
		set imageNaturalHeight to 9
	else
		set naturalImageSize to theImage's |size|()
		set imageNaturalWidth to (width of naturalImageSize) as real
		set imageNaturalHeight to (height of naturalImageSize) as real
		if imageNaturalWidth is less than or equal to 0 or imageNaturalHeight is less than or equal to 0 then
			set imageNaturalWidth to 16
			set imageNaturalHeight to 9
		end if
	end if
	
	-- 通常レイアウトのコンテンツ高を、実際のレイアウトと同じ寸法から仮計算する。
	-- 下から「最下段 → モード → 情報3行 → 案内書 → Version → 挨拶文 → 画像」
	-- の順に積み上げる。
	set normalWindowWidth to 760
	set normalImageWidth to 450
	set normalImageHeight to round (normalImageWidth * imageNaturalHeight / imageNaturalWidth)
	set normalGreetingHeight to 24
	set normalGreetingSideGap to 24
	set normalTopContentMargin to 24
	
	set normalModeBoxY to 68
	set normalModeBoxHeight to 162
	set normalGapModeToInfo to 12
	set normalInfoRowHeight to 28
	set normalGapInfoToReset to 6
	set normalResetRowHeight to 20
	set normalGapResetToPlayer to 8
	set normalPlayerFieldHeight to 26
	set normalGapPlayerToGuide to 14
	set normalWebButtonHeight to 34
	set normalGapGuideToVersion to 8
	set normalVersionBoxHeight to 88
	
	set normalModeBoxTopY to normalModeBoxY + normalModeBoxHeight
	set normalIndependentY to normalModeBoxTopY + normalGapModeToInfo
	set normalResetY to normalIndependentY + normalInfoRowHeight + normalGapInfoToReset
	set normalPlayerY to normalResetY + normalResetRowHeight + normalGapResetToPlayer
	set normalPlayerRowTopY to normalPlayerY + normalPlayerFieldHeight
	set normalWebButtonY to normalPlayerRowTopY + normalGapPlayerToGuide
	set normalVersionBoxY to normalWebButtonY + normalWebButtonHeight + normalGapGuideToVersion
	set normalVersionBoxTopY to normalVersionBoxY + normalVersionBoxHeight
	set normalImageY to normalVersionBoxTopY + normalGreetingHeight + (normalGreetingSideGap * 2)
	set normalWindowHeight to normalImageY + normalImageHeight + normalTopContentMargin
	
	-- contentRect から、タイトルバー等を含む実際のNSWindow全体の大きさを求める。
	set normalContentRect to current application's NSMakeRect(0, 0, normalWindowWidth, normalWindowHeight)
	set normalFrameRect to current application's NSWindow's frameRectForContentRect:normalContentRect styleMask:7
	set normalFrameWidth to (current application's NSWidth(normalFrameRect)) as real
	set normalFrameHeight to (current application's NSHeight(normalFrameRect)) as real
	
	if forceCompactLayout then
		set compactLayout to true
	else if normalFrameWidth is greater than visibleWidth or normalFrameHeight is greater than visibleHeight then
		set compactLayout to true
	else
		set compactLayout to false
	end if
	
	if compactLayout then
		set windowWidth to 700
		set imageX to 185
		set imageWidth to 390
		set imageHeight to round (imageWidth * imageNaturalHeight / imageNaturalWidth)
		set greetingHeight to 24
		set compactGreetingGap to 16
		set compactTopMargin to 16
		set versionBoxHeight to 64
		set versionLabelInsetY to 39
		set versionPopupInsetY to 6
		set webButtonHeight to 30
		set gapPlayerToGuide to 10
		set gapGuideToVersion to 10
		
		-- 最下段を「下余白 → ボタン → 余白 → モードカード」の順で相対配置する。
		set bottomMargin to 14
		set gapButtonsToMode to 12
		set actionButtonY to bottomMargin
		set modeBoxY to actionButtonY + actionButtonHeight + gapButtonsToMode
		
		set modeBoxHeight to 128
		set modeTitleY to modeBoxY + 100
		set modePopupY to modeBoxY + 62
		set childY1 to modeBoxY + 34
		set childY2 to modeBoxY + 5
		set macroY to modeBoxY + 62
	else
		set windowWidth to 760
		set imageX to 155
		set imageWidth to 450
		set imageHeight to round (imageWidth * imageNaturalHeight / imageNaturalWidth)
		set greetingHeight to 24
		
		-- 通常レイアウトでは、挨拶文を画像下端とVersionカード上端の
		-- ちょうど中央に置く。上下の空きは同じ24pxにする。
		set greetingSideGap to 24
		set topContentMargin to 24
		
		-- 最下段ボタンとウインドウ下端の余白は従来どおり24px。
		set outerVerticalGap to 24
		
		set versionBoxHeight to 88
		set versionLabelInsetY to 56
		set versionPopupInsetY to 20
		set webButtonHeight to 34
		set gapPlayerToGuide to 14
		set gapGuideToVersion to 8
		set modeBoxY to 68
		set modeBoxHeight to 162
		set modeTitleY to 200
		set modePopupY to 160
		set childY1 to 120
		set childY2 to 88
		set macroY to 160
		set actionButtonY to outerVerticalGap
	end if
	
	-- 既存の横座標は760px幅を基準にしている。
	-- コンパクト時はウインドウ幅を700pxにし、全体を30px左へ寄せて左右余白を均等に詰める。
	set horizontalOffset to (windowWidth - 760) / 2
	
	-- プレイヤー情報まわりの3行は、モードカードの上端を基準に相対配置する。
	-- これにより、通常／コンパクトのどちらでも各行の間隔が一定になり、
	-- リセットボタンや言語／画面のポップアップが互いに重ならない。
	set infoRowHeight to 28
	set resetRowHeight to 20
	set playerFieldHeight to 26
	if compactLayout then
		-- コンパクトでは、モードカード上側の余白を
		-- 最下段ボタンとの下側余白と同じ値にする。
		set gapModeToInfo to gapButtonsToMode
	else
		set gapModeToInfo to 12
	end if
	set gapInfoToReset to 6
	set gapResetToPlayer to 8
	
	set modeBoxTopY to modeBoxY + modeBoxHeight
	set independentY to modeBoxTopY + gapModeToInfo
	set resetY to independentY + infoRowHeight + gapInfoToReset
	set playerY to resetY + resetRowHeight + gapResetToPlayer
	
	-- 中央部分も同じ相対配置にする。
	-- プレイヤー情報の上端から一定の余白を取り、その上に案内書、
	-- さらに一定の余白を取ってVersionカードを積み上げる。
	set playerRowTopY to playerY + playerFieldHeight
	set webButtonY to playerRowTopY + gapPlayerToGuide
	set versionBoxY to webButtonY + webButtonHeight + gapGuideToVersion
	set versionLabelY to versionBoxY + versionLabelInsetY
	set versionPopupY to versionBoxY + versionPopupInsetY
	
	set versionBoxTopY to versionBoxY + versionBoxHeight
	
	if compactLayout then
		-- コンパクトレイアウトでも上部を完全な相対配置にする。
		-- Versionカード → 16px → 挨拶文 → 16px → 画像
		set greetingY to versionBoxTopY + compactGreetingGap
		set imageY to greetingY + greetingHeight + compactGreetingGap
		
		-- 画像上端にも16pxの余白を確保し、必要なウインドウ高を自動計算する。
		set windowHeight to imageY + imageHeight + compactTopMargin
	else
		-- 通常レイアウトでは、Versionカード上端から画像下端までの空間を、
		-- 「24px + 挨拶文 + 24px」にする。
		set imageY to versionBoxTopY + greetingHeight + (greetingSideGap * 2)
		
		-- ImageView自体を元画像の縦横比に合わせているため、imageYは
		-- 実際に見えている画像の下端と一致する。その下端とVersionカード上端の
		-- 間で挨拶文を自動的に中央配置する。
		set greetingY to versionBoxTopY + ((imageY - versionBoxTopY - greetingHeight) / 2)
		
		-- 画像上端に24pxの余白を確保し、通常レイアウトの高さを自動決定する。
		set windowHeight to imageY + imageHeight + topContentMargin
	end if
	
	set winRect to current application's NSMakeRect(0, 0, windowWidth, windowHeight)
	set nswin to current application's NSWindow's alloc()'s initWithContentRect:winRect styleMask:7 backing:2 defer:false
	nswin's setTitle:(my windowTitleForVersion())
	
	set mainWindow to nswin
	
	nswin's setReleasedWhenClosed:false
	nswin's setDelegate:me
	
	set imgViewRect to current application's NSMakeRect(imageX + horizontalOffset, imageY, imageWidth, imageHeight)
	set imgView to current application's NSImageView's alloc()'s initWithFrame:imgViewRect
	imgView's setImage:theImage
	imgView's setImageScaling:(current application's NSImageScaleProportionallyUpOrDown)
	nswin's contentView()'s addSubview:imgView
	
	if mylanguage is "English" then
		set greetingText to "Hello, " & myname & ". Welcome to the Dungeons of Doom..."
	else
		set greetingText to "やあ、" & myname & "。運命の洞窟へようこそ・・・"
	end if
	
	set greetingRect to current application's NSMakeRect(115 + horizontalOffset, greetingY, 560, greetingHeight)
	set greetingLabel to current application's NSTextField's alloc()'s initWithFrame:greetingRect
	greetingLabel's setStringValue:greetingText
	greetingLabel's setFont:(current application's NSFont's fontWithName:"Menlo" |size|:16)
	greetingLabel's setAlignment:(current application's NSTextAlignmentCenter)
	greetingLabel's setEditable:false
	greetingLabel's setSelectable:false
	greetingLabel's setDrawsBackground:false
	greetingLabel's setBordered:false
	nswin's contentView()'s addSubview:greetingLabel
	
	-- Versionセクション：透明背景の角丸枠線内に、中央揃えの見出しと操作部品を配置する。
	set versionBoxRect to current application's NSMakeRect(270 + horizontalOffset, versionBoxY, 220, versionBoxHeight)
	set versionBox to current application's NSBox's alloc()'s initWithFrame:versionBoxRect
	versionBox's setTitle:""
	versionBox's setBoxType:(current application's NSBoxCustom)
	versionBox's setBorderType:(current application's NSLineBorder)
	versionBox's setBorderColor:(current application's NSColor's separatorColor())
	versionBox's setBorderWidth:1.0
	versionBox's setCornerRadius:10.0
	versionBox's setFillColor:(current application's NSColor's clearColor())
	nswin's contentView()'s addSubview:versionBox
	
	set rogueVersionLabelRect to current application's NSMakeRect(270 + horizontalOffset, versionLabelY, 220, 20)
	set rogueVersionLabel to current application's NSTextField's alloc()'s initWithFrame:rogueVersionLabelRect
	rogueVersionLabel's setStringValue:(my versionLabelText())
	rogueVersionLabel's setFont:(current application's NSFont's systemFontOfSize:13)
	rogueVersionLabel's setAlignment:(current application's NSTextAlignmentCenter)
	rogueVersionLabel's setEditable:false
	rogueVersionLabel's setSelectable:false
	rogueVersionLabel's setDrawsBackground:false
	rogueVersionLabel's setBordered:false
	nswin's contentView()'s addSubview:rogueVersionLabel
	
	set versionPopup to my addPopupOnlyToWindow(nswin, 305 + horizontalOffset, versionPopupY, 150, 28, my localizedVersionItems(), mygameversion)
	versionPopup's cell()'s setAlignment:(current application's NSTextAlignmentCenter)
	
	-- プレイヤー情報
	if mylanguage is "English" then
		set defaultButtonTitle to "Reset"
	else
		set defaultButtonTitle to "リセット"
	end if
	
	set nameLabel to my addLabelToWindow(nswin, 110 + horizontalOffset, playerY, 110, 28, my labelText("プレイヤー名", "Player name"))
	set nameField to current application's NSTextField's alloc()'s initWithFrame:(current application's NSMakeRect(230 + horizontalOffset, playerY, 170, playerFieldHeight))
	nameField's setStringValue:myname
	nameField's setFont:(current application's NSFont's systemFontOfSize:13)
	nameField's setTarget:me
	nameField's setAction:"textFieldChanged:"
	nswin's contentView()'s addSubview:nameField
	
	set nameResetButton to current application's NSButton's alloc()'s initWithFrame:(current application's NSMakeRect(336 + horizontalOffset, resetY, 64, resetRowHeight))
	nameResetButton's setTitle:defaultButtonTitle
	nameResetButton's setFont:(current application's NSFont's systemFontOfSize:10)
	nameResetButton's setBezelStyle:(current application's NSBezelStyleRounded)
	nameResetButton's setTag:1
	nameResetButton's setTarget:me
	nameResetButton's setAction:"resetButtonClicked:"
	nswin's contentView()'s addSubview:nameResetButton
	
	set fruitLabel to my addLabelToWindow(nswin, 405 + horizontalOffset, playerY, 110, 28, my labelText("好きな果物", "Favorite fruit"))
	set fruitField to current application's NSTextField's alloc()'s initWithFrame:(current application's NSMakeRect(525 + horizontalOffset, playerY, 170, playerFieldHeight))
	fruitField's setStringValue:myfruit
	fruitField's setFont:(current application's NSFont's systemFontOfSize:13)
	fruitField's setTarget:me
	fruitField's setAction:"textFieldChanged:"
	nswin's contentView()'s addSubview:fruitField
	
	set fruitResetButton to current application's NSButton's alloc()'s initWithFrame:(current application's NSMakeRect(631 + horizontalOffset, resetY, 64, resetRowHeight))
	fruitResetButton's setTitle:defaultButtonTitle
	fruitResetButton's setFont:(current application's NSFont's systemFontOfSize:10)
	fruitResetButton's setBezelStyle:(current application's NSBezelStyleRounded)
	fruitResetButton's setTag:2
	fruitResetButton's setTarget:me
	fruitResetButton's setAction:"resetButtonClicked:"
	nswin's contentView()'s addSubview:fruitResetButton
	
	-- 独立した表示設定
	set languageLabel to my addLabelToWindow(nswin, 110 + horizontalOffset, independentY, 110, 28, my labelText("言語 / Language", "Language / 言語"))
	set languagePopup to my addPopupOnlyToWindow(nswin, 230 + horizontalOffset, independentY, 170, 28, {"日本語", "English"}, mylanguage)
	set fontLabel to my addLabelToWindow(nswin, 405 + horizontalOffset, independentY, 110, 28, my labelText("画面", "Display"))
	set fontPopup to my addPopupOnlyToWindow(nswin, 525 + horizontalOffset, independentY, 170, 28, my localizedFontItems(), my displayFont(myfont))
	
	-- モードセクション：Versionと同じ透明背景＋角丸枠線スタイルにする。
	set modeBoxRect to current application's NSMakeRect(58 + horizontalOffset, modeBoxY, 645, modeBoxHeight)
	set modeBox to current application's NSBox's alloc()'s initWithFrame:modeBoxRect
	modeBox's setTitle:""
	modeBox's setBoxType:(current application's NSBoxCustom)
	modeBox's setBorderType:(current application's NSLineBorder)
	modeBox's setBorderColor:(current application's NSColor's separatorColor())
	modeBox's setBorderWidth:1.0
	modeBox's setCornerRadius:10.0
	modeBox's setFillColor:(current application's NSColor's clearColor())
	nswin's contentView()'s addSubview:modeBox
	
	-- カード左端から18px内側に見出しを置く。
	set modeTitleRect to current application's NSMakeRect(82 + horizontalOffset, modeTitleY, 120, 20)
	set modeTitleLabel to current application's NSTextField's alloc()'s initWithFrame:modeTitleRect
	modeTitleLabel's setStringValue:(my labelText("モード", "Mode"))
	modeTitleLabel's setFont:(current application's NSFont's systemFontOfSize:13)
	modeTitleLabel's setAlignment:(current application's NSTextAlignmentLeft)
	modeTitleLabel's setEditable:false
	modeTitleLabel's setSelectable:false
	modeTitleLabel's setDrawsBackground:false
	modeTitleLabel's setBordered:false
	nswin's contentView()'s addSubview:modeTitleLabel
	
	-- 枠内の最上段：モード本体を左寄せにする
	set modePopup to my addPopupOnlyToWindow(nswin, 90 + horizontalOffset, modePopupY, 180, 28, my localizedModeItems(), my displayMode(gamemode))
	
	-- 下位グループ：モードより一段下げて、左右2列で配置
	set childLabelLeftX to 90 + horizontalOffset
	set childControlLeftX to 215 + horizontalOffset
	set childLabelRightX to 390 + horizontalOffset
	set childControlRightX to 530 + horizontalOffset
	
	set colorLabel to my addLabelToWindow(nswin, childLabelLeftX, childY1, 110, 28, my labelText("カラー表示", "Color"))
	set colorPopup to my addPopupOnlyToWindow(nswin, childControlLeftX, childY1, 150, 28, my localizedColorItems(), my displayColor(mycolor))
	set passgoLabel to my addLabelToWindow(nswin, childLabelLeftX, childY2, 110, 28, my labelText("曲がり角", "Corners"))
	set passgoPopup to my addPopupOnlyToWindow(nswin, childControlLeftX, childY2, 150, 28, my localizedPassgoItems(), my displayPassgo(mypassgo))
	
	set terseLabel to my addLabelToWindow(nswin, childLabelRightX, childY2, 130, 28, my labelText("表示の長さ", "Message length"))
	set tersePopup to my addPopupOnlyToWindow(nswin, childControlRightX, childY2, 150, 28, my localizedTerseItems(), my displayTerse(myterse))
	
	set jumpLabel to my addLabelToWindow(nswin, childLabelLeftX, childY1, 110, 28, my labelText("ジャンプ", "Jump"))
	set jumpPopup to my addPopupOnlyToWindow(nswin, childControlLeftX, childY1, 150, 28, my localizedJumpItems(), my displayJump(myjump))
	set askmeLabel to my addLabelToWindow(nswin, childLabelRightX, childY2, 130, 28, my labelText("未識別品の確認", "Unidentified items"))
	set askmePopup to my addPopupOnlyToWindow(nswin, childControlRightX, childY2, 150, 28, my localizedAskmeItems(), my displayAskme(myaskme))
	set terminalDisplayLabel to my addLabelToWindow(nswin, childLabelRightX, childY2, 130, 28, my labelText("端末表示", "Terminal color"))
	set terminalDisplayPopup to my addPopupOnlyToWindow(nswin, childControlRightX, childY2, 150, 28, my localizedTerminalDisplayItems(), my displayTerminalDisplay(myterminaldisplay))
	
	set mapcharsLabel to my addLabelToWindow(nswin, childLabelLeftX, childY2, 110, 28, my labelText("マップ文字", "Map characters"))
	set mapcharsPopup to my addPopupOnlyToWindow(nswin, childControlLeftX, childY2, 150, 28, my localizedMapCharsItems(), my displayMapChars(mymapchars))
	set monsterLabel to my addLabelToWindow(nswin, childLabelRightX, childY1, 130, 28, my labelText("怪物", "Monsters"))
	set monsterPopup to my addPopupOnlyToWindow(nswin, childControlRightX, childY1, 150, 28, my localizedMonsterItems(), my displayMonster(mymonster))
	set commandsLabel to my addLabelToWindow(nswin, childLabelRightX, childY1, 130, 28, my labelText("キー操作", "Key bindings"))
	set commandsPopup to my addPopupOnlyToWindow(nswin, childControlRightX, childY1, 150, 28, my localizedCommandsItems(), my displayCommands(mycommands))
	set macroLabel to my addLabelToWindow(nswin, childLabelRightX, macroY, 130, 28, my labelText("マクロ", "Macro"))
	set macroField to current application's NSTextField's alloc()'s initWithFrame:(current application's NSMakeRect(childControlRightX, macroY, 150, 26))
	macroField's setStringValue:mymacro
	macroField's setFont:(current application's NSFont's systemFontOfSize:13)
	macroField's setTarget:me
	macroField's setAction:"textFieldChanged:"
	nswin's contentView()'s addSubview:macroField
	
	
	if mylanguage is "English" then
		set startTitle to "Start adventure"
		set resumeTitle to "Resume saved game"
		set scoreTitle to "Show scores"
		set tombTitle to "Show tombstone"
		set webTitle to "Guidebook"
	else
		set startTitle to "冒険をはじめる"
		set resumeTitle to "セーブから再開"
		set scoreTitle to "スコアを表示"
		set tombTitle to "墓標を表示"
		set webTitle to "【運命の洞窟】への案内書"
	end if
	
	-- 最下段は、既存の操作ボタン4個と詳細設定ボタンの計5個を中央揃えにする。
	-- 全幅 4×125 + 100 + 4×12 = 648px。700pxのコンパクト画面でも左右26pxを確保する。
	set btnWidth to 125
	set advancedBtnWidth to 100
	set btnHeight to actionButtonHeight
	set spacing to 12
	set totalButtonWidth to (4 * btnWidth) + advancedBtnWidth + (4 * spacing)
	set startX to (windowWidth - totalButtonWidth) / 2
	
	set actionTitles to {startTitle, resumeTitle, scoreTitle, tombTitle}
	repeat with i from 1 to 4
		set itemTitle to item i of actionTitles
		set btnX to startX + (i - 1) * (btnWidth + spacing)
		set btnRect to current application's NSMakeRect(btnX, actionButtonY, btnWidth, btnHeight)
		set btn to (current application's NSButton's alloc()'s initWithFrame:btnRect)
		(btn's setTitle:itemTitle)
		-- 英語の「Resume saved game」も125pxに収まるよう文字サイズを調整する。
		if mylanguage is "English" then
			(btn's setFont:(current application's NSFont's systemFontOfSize:11))
		else
			(btn's setFont:(current application's NSFont's systemFontOfSize:12))
		end if
		(btn's setBezelStyle:(current application's NSBezelStyleRounded))
		(btn's setTag:(100 + i))
		
		if i is 1 then
			set startButton to btn
			(btn's setKeyEquivalent:return)
		else if i is 2 then
			set resumeButton to btn
		else if i is 3 then
			set scoreButton to btn
		else if i is 4 then
			set tombstoneButton to btn
		end if
		
		if i is 4 and mygameversion is "Clone III" then
			(btn's setEnabled:false)
		end if
		
		(btn's setTarget:me)
		(btn's setAction:"buttonClicked:")
		(nswin's contentView()'s addSubview:btn)
	end repeat
	
	-- 5個目を右端に配置。未対応バージョンでは隠さず無効化して配置を維持する。
	set advancedBtnX to startX + (4 * (btnWidth + spacing))
	set allOptionsButton to current application's NSButton's alloc()'s initWithFrame:(current application's NSMakeRect(advancedBtnX, actionButtonY, advancedBtnWidth, btnHeight))
	allOptionsButton's setTitle:(my labelText("詳細設定", "More Options…"))
	if mylanguage is "English" then
		allOptionsButton's setFont:(current application's NSFont's systemFontOfSize:11)
	else
		allOptionsButton's setFont:(current application's NSFont's systemFontOfSize:12)
	end if
	allOptionsButton's setBezelStyle:(current application's NSBezelStyleRounded)
	allOptionsButton's setTarget:me
	allOptionsButton's setAction:"allOptionsButtonClicked:"
	nswin's contentView()'s addSubview:allOptionsButton
	
	-- 案内書ボタンはプレイヤー情報とVersionの間に、指定した上下余白を保って相対配置
	set webRect to current application's NSMakeRect(260 + horizontalOffset, webButtonY, 240, webButtonHeight)
	set webButton to current application's NSButton's alloc()'s initWithFrame:webRect
	webButton's setTitle:webTitle
	webButton's setBezelStyle:(current application's NSBezelStyleRounded)
	webButton's setControlSize:(current application's NSControlSizeLarge)
	webButton's setFont:(current application's NSFont's systemFontOfSize:13)
	webButton's setTag:105
	webButton's setTarget:me
	webButton's setAction:"buttonClicked:"
	nswin's contentView()'s addSubview:webButton
	
	-- 隠し機能用：見えない位置のボタンに「+」キーを割り当てる
	set wizardButton to current application's NSButton's alloc()'s initWithFrame:(current application's NSMakeRect(-100, -100, 1, 1))
	wizardButton's setTitle:""
	wizardButton's setBordered:false
	wizardButton's setKeyEquivalent:"+"
	wizardButton's setTarget:me
	wizardButton's setAction:"wizardKeyAction:"
	nswin's contentView()'s addSubview:wizardButton
	
	my refreshMainWindowControls()
	
	my centerWindowInVisibleFrame(nswin)
	nswin's makeKeyAndOrderFront:(missing value)
	nswin's makeFirstResponder:startButton
end createWindow:

on centerWindowInVisibleFrame(theWindow)
	set theScreen to current application's NSScreen's mainScreen()
	set visibleFrame to theScreen's visibleFrame()
	set windowFrame to theWindow's frame()
	
	set visibleX to (current application's NSMinX(visibleFrame)) as real
	set visibleY to (current application's NSMinY(visibleFrame)) as real
	set visibleWidth to (current application's NSWidth(visibleFrame)) as real
	set visibleHeight to (current application's NSHeight(visibleFrame)) as real
	set windowWidth to (current application's NSWidth(windowFrame)) as real
	set windowHeight to (current application's NSHeight(windowFrame)) as real
	
	set visibleMaxX to visibleX + visibleWidth
	set visibleMaxY to visibleY + visibleHeight
	set maxOriginX to visibleMaxX - windowWidth
	set maxOriginY to visibleMaxY - windowHeight
	
	set newX to visibleX + ((visibleWidth - windowWidth) / 2)
	set newY to visibleY + ((visibleHeight - windowHeight) / 2)
	
	-- Dockの位置が下・左・右のどこであっても、上下左右すべてをvisibleFrame内へ収める。
	if windowWidth is less than or equal to visibleWidth then
		if newX < visibleX then set newX to visibleX
		if newX > maxOriginX then set newX to maxOriginX
	else
		set newX to visibleX
	end if
	
	if windowHeight is less than or equal to visibleHeight then
		if newY < visibleY then set newY to visibleY
		if newY > maxOriginY then set newY to maxOriginY
	else
		set newY to visibleY
	end if
	
	theWindow's setFrameOrigin:(current application's NSMakePoint(newX, newY))
end centerWindowInVisibleFrame

on addLabelToWindow(nswin, labelX, labelY, labelWidth, labelHeight, labelTitle)
	set labelRect to current application's NSMakeRect(labelX, labelY, labelWidth, labelHeight)
	set theLabel to current application's NSTextField's alloc()'s initWithFrame:labelRect
	theLabel's setStringValue:labelTitle
	theLabel's setFont:(current application's NSFont's systemFontOfSize:13)
	theLabel's setAlignment:(current application's NSTextAlignmentRight)
	theLabel's setEditable:false
	theLabel's setSelectable:false
	theLabel's setDrawsBackground:false
	theLabel's setBordered:false
	nswin's contentView()'s addSubview:theLabel
	return theLabel
end addLabelToWindow

on addPopupToWindow(nswin, labelX, controlX, rowY, labelWidth, controlWidth, labelTitle, itemList, selectedItem)
	my addLabelToWindow(nswin, labelX, rowY, labelWidth, 28, labelTitle)
	return my addPopupOnlyToWindow(nswin, controlX, rowY, controlWidth, 28, itemList, selectedItem)
end addPopupToWindow

on addPopupOnlyToWindow(nswin, controlX, rowY, controlWidth, rowHeight, itemList, selectedItem)
	set popupRect to current application's NSMakeRect(controlX, rowY - 1, controlWidth, rowHeight)
	set thePopup to current application's NSPopUpButton's alloc()'s initWithFrame:popupRect pullsDown:false
	thePopup's addItemsWithTitles:itemList
	thePopup's selectItemWithTitle:selectedItem
	thePopup's setTarget:me
	thePopup's setAction:"settingChanged:"
	nswin's contentView()'s addSubview:thePopup
	return thePopup
end addPopupOnlyToWindow

on labelText(jpText, enText)
	if mylanguage is "English" then
		return enText
	else
		return jpText
	end if
end labelText

on versionLabelText()
	if mywizardmode is "on" then
		return "Version ✦"
	else
		return "Version"
	end if
end versionLabelText

on windowTitleForVersion()
	if mygameversion is "Hybrid" then
		return "Rogue Hybrid Edition"
	else if mygameversion is "クローン２" then
		return "ローグ・クローン２"
	else
		return "Rogue " & mygameversion
	end if
end windowTitleForVersion

-- ============================================================
-- メインウインドウ上の設定変更
-- ============================================================
on refreshMainWindowControls()
	my applyLanguageSettings()
	my applyGameVersionSettings()
	my syncFruitForLanguage()
	
	if mainWindow is not missing value then
		mainWindow's setTitle:(my windowTitleForVersion())
	end if
	
	if greetingLabel is not missing value then
		if mylanguage is "English" then
			set greetingText to "Hello, " & myname & ". Welcome to the Dungeons of Doom..."
		else
			set greetingText to "やあ、" & myname & "。運命の洞窟へようこそ・・・"
		end if
		greetingLabel's setStringValue:greetingText
	end if
	
	if rogueVersionLabel is not missing value then
		rogueVersionLabel's setStringValue:(my versionLabelText())
	end if
	
	if nameLabel is not missing value then
		nameLabel's setStringValue:(my labelText("プレイヤー名", "Player name"))
	end if
	if fruitLabel is not missing value then
		fruitLabel's setStringValue:(my labelText("好きな果物", "Favorite fruit"))
	end if
	if languageLabel is not missing value then
		languageLabel's setStringValue:(my labelText("言語 / Language", "Language / 言語"))
	end if
	if fontLabel is not missing value then
		fontLabel's setStringValue:(my labelText("画面", "Display"))
	end if
	if modeTitleLabel is not missing value then
		modeTitleLabel's setStringValue:(my labelText("モード", "Mode"))
	end if
	if allOptionsButton is not missing value then
		allOptionsButton's setTitle:(my labelText("詳細設定", "More Options…"))
		set allOptionsSupported to (mygameversion is in {"5.4", "Clone III", "DOS Tribute", "3.6", "5.3", "5.2", "3.4", "Clone II", "クローン２", "Hybrid"})
		-- 非対応版でも右端のボタン位置を変えず、無効表示で統一する。
		allOptionsButton's setHidden:false
		allOptionsButton's setEnabled:allOptionsSupported
	end if
	if colorLabel is not missing value then
		colorLabel's setStringValue:(my labelText("カラー表示", "Color"))
	end if
	if passgoLabel is not missing value then
		passgoLabel's setStringValue:(my labelText("曲がり角", "Corners"))
	end if
	if terseLabel is not missing value then
		terseLabel's setStringValue:(my labelText("表示の長さ", "Message length"))
	end if
	if jumpLabel is not missing value then
		jumpLabel's setStringValue:(my labelText("ジャンプ", "Jump"))
	end if
	if askmeLabel is not missing value then
		askmeLabel's setStringValue:(my labelText("未識別品の確認", "Unidentified items"))
	end if
	if terminalDisplayLabel is not missing value then
		terminalDisplayLabel's setStringValue:(my labelText("端末表示", "Terminal color"))
	end if
	
	if mapcharsLabel is not missing value then
		mapcharsLabel's setStringValue:(my labelText("マップ文字", "Map characters"))
	end if
	if monsterLabel is not missing value then
		monsterLabel's setStringValue:(my labelText("怪物", "Monsters"))
	end if
	if commandsLabel is not missing value then
		commandsLabel's setStringValue:(my labelText("キー操作", "Key bindings"))
	end if
	if macroLabel is not missing value then
		macroLabel's setStringValue:(my labelText("マクロ", "Macro"))
	end if
	
	if nameResetButton is not missing value then
		if mylanguage is "English" then
			nameResetButton's setTitle:"Reset"
			fruitResetButton's setTitle:"Reset"
		else
			nameResetButton's setTitle:"リセット"
			fruitResetButton's setTitle:"リセット"
		end if
	end if
	
	if startButton is not missing value then
		if mylanguage is "English" then
			set actionFont to current application's NSFont's systemFontOfSize:11
		else
			set actionFont to current application's NSFont's systemFontOfSize:12
		end if
		startButton's setFont:actionFont
		resumeButton's setFont:actionFont
		scoreButton's setFont:actionFont
		tombstoneButton's setFont:actionFont
		allOptionsButton's setFont:actionFont
		if mylanguage is "English" then
			startButton's setTitle:"Start adventure"
			resumeButton's setTitle:"Resume saved game"
			scoreButton's setTitle:"Show scores"
			tombstoneButton's setTitle:"Show tombstone"
			webButton's setTitle:"Guidebook"
		else
			startButton's setTitle:"冒険をはじめる"
			resumeButton's setTitle:"セーブから再開"
			scoreButton's setTitle:"スコアを表示"
			tombstoneButton's setTitle:"墓標を表示"
			webButton's setTitle:"【運命の洞窟】への案内書"
		end if
	end if
	
	if versionPopup is not missing value then
		versionPopup's removeAllItems()
		versionPopup's addItemsWithTitles:(my localizedVersionItems())
		versionPopup's selectItemWithTitle:mygameversion
	end if
	
	if languagePopup is not missing value then
		if my isJapaneseOnlyVersion() then
			set mylanguage to "日本語"
			languagePopup's selectItemWithTitle:"日本語"
			languagePopup's setEnabled:false
		else
			languagePopup's selectItemWithTitle:mylanguage
			languagePopup's setEnabled:true
		end if
	end if
	
	if modePopup is not missing value then
		modePopup's removeAllItems()
		modePopup's addItemsWithTitles:(my localizedModeItems())
		modePopup's selectItemWithTitle:(my displayMode(gamemode))
	end if
	
	if colorPopup is not missing value then
		colorPopup's removeAllItems()
		colorPopup's addItemsWithTitles:(my localizedColorItems())
		colorPopup's selectItemWithTitle:(my displayColor(mycolor))
	end if
	
	
	if tersePopup is not missing value then
		tersePopup's removeAllItems()
		tersePopup's addItemsWithTitles:(my localizedTerseItems())
		tersePopup's selectItemWithTitle:(my displayTerse(myterse))
	end if
	
	if passgoPopup is not missing value then
		passgoPopup's removeAllItems()
		passgoPopup's addItemsWithTitles:(my localizedPassgoItems())
		passgoPopup's selectItemWithTitle:(my displayPassgo(mypassgo))
	end if
	
	if jumpPopup is not missing value then
		jumpPopup's removeAllItems()
		jumpPopup's addItemsWithTitles:(my localizedJumpItems())
		jumpPopup's selectItemWithTitle:(my displayJump(myjump))
	end if
	if askmePopup is not missing value then
		askmePopup's removeAllItems()
		askmePopup's addItemsWithTitles:(my localizedAskmeItems())
		askmePopup's selectItemWithTitle:(my displayAskme(myaskme))
	end if
	if terminalDisplayPopup is not missing value then
		terminalDisplayPopup's removeAllItems()
		terminalDisplayPopup's addItemsWithTitles:(my localizedTerminalDisplayItems())
		terminalDisplayPopup's selectItemWithTitle:(my displayTerminalDisplay(myterminaldisplay))
	end if
	
	if mapcharsPopup is not missing value then
		mapcharsPopup's removeAllItems()
		mapcharsPopup's addItemsWithTitles:(my localizedMapCharsItems())
		mapcharsPopup's selectItemWithTitle:(my displayMapChars(mymapchars))
	end if
	
	if monsterPopup is not missing value then
		monsterPopup's removeAllItems()
		monsterPopup's addItemsWithTitles:(my localizedMonsterItems())
		monsterPopup's selectItemWithTitle:(my displayMonster(mymonster))
	end if
	
	if commandsPopup is not missing value then
		commandsPopup's removeAllItems()
		commandsPopup's addItemsWithTitles:(my localizedCommandsItems())
		commandsPopup's selectItemWithTitle:(my displayCommands(mycommands))
	end if
	
	if macroField is not missing value then
		macroField's setStringValue:mymacro
	end if
	
	if fontPopup is not missing value then
		fontPopup's removeAllItems()
		fontPopup's addItemsWithTitles:(my localizedFontItems())
		fontPopup's selectItemWithTitle:(my displayFont(myfont))
	end if
	
	if colorLabel is not missing value then
		if my versionHasColor() then
			colorLabel's setHidden:false
			colorPopup's setHidden:false
		else
			colorLabel's setHidden:true
			colorPopup's setHidden:true
		end if
		
		if my versionHasPassgo() then
			passgoLabel's setHidden:false
			passgoPopup's setHidden:false
		else
			passgoLabel's setHidden:true
			passgoPopup's setHidden:true
		end if
		
		if my versionHasTerse() then
			terseLabel's setHidden:false
			tersePopup's setHidden:false
		else
			terseLabel's setHidden:true
			tersePopup's setHidden:true
		end if
		
		if my versionHasJump() then
			jumpLabel's setHidden:false
			jumpPopup's setHidden:false
		else
			jumpLabel's setHidden:true
			jumpPopup's setHidden:true
		end if
		
		if my versionHasAskme() then
			askmeLabel's setHidden:false
			askmePopup's setHidden:false
		else
			askmeLabel's setHidden:true
			askmePopup's setHidden:true
		end if
		
		set crtVisible to (mygameversion is "3.4" or mygameversion is "3.6" or mygameversion is "5.3" or mygameversion is "Clone II")
		terminalDisplayLabel's setHidden:(not crtVisible)
		terminalDisplayPopup's setHidden:(not crtVisible)
		
		if my versionHasMapChars() then
			mapcharsLabel's setHidden:false
			mapcharsPopup's setHidden:false
		else
			mapcharsLabel's setHidden:true
			mapcharsPopup's setHidden:true
		end if
		
		if my versionHasMonster() then
			monsterLabel's setHidden:false
			monsterPopup's setHidden:false
		else
			monsterLabel's setHidden:true
			monsterPopup's setHidden:true
		end if
		
		if my versionHasCommands() then
			commandsLabel's setHidden:false
			commandsPopup's setHidden:false
		else
			commandsLabel's setHidden:true
			commandsPopup's setHidden:true
		end if
		
		
		if my versionHasMacro() then
			macroLabel's setHidden:false
			macroField's setHidden:false
		else
			macroLabel's setHidden:true
			macroField's setHidden:true
		end if
		
		if compactLayout then
			set layoutXOffset to -30
			set layoutChildY1 to 92
			set layoutChildControlY1 to 91
			set layoutChildY2 to 63
			set layoutChildControlY2 to 62
			set layoutMacroY to 120
		else
			set layoutXOffset to 0
			set layoutChildY1 to 120
			set layoutChildControlY1 to 119
			set layoutChildY2 to 88
			set layoutChildControlY2 to 87
			set layoutMacroY to 160
		end if
		
		if mygameversion is "Hybrid" then
			colorLabel's setFrame:(current application's NSMakeRect(90 + layoutXOffset, layoutChildY1, 110, 28))
			colorPopup's setFrame:(current application's NSMakeRect(215 + layoutXOffset, layoutChildControlY1, 150, 28))
			mapcharsLabel's setFrame:(current application's NSMakeRect(90 + layoutXOffset, layoutChildY2, 110, 28))
			mapcharsPopup's setFrame:(current application's NSMakeRect(215 + layoutXOffset, layoutChildControlY2, 150, 28))
			monsterLabel's setFrame:(current application's NSMakeRect(390 + layoutXOffset, layoutChildY1, 130, 28))
			monsterPopup's setFrame:(current application's NSMakeRect(530 + layoutXOffset, layoutChildControlY1, 150, 28))
			macroLabel's setFrame:(current application's NSMakeRect(390 + layoutXOffset, layoutMacroY, 130, 28))
			macroField's setFrame:(current application's NSMakeRect(530 + layoutXOffset, layoutMacroY, 150, 26))
			terseLabel's setFrame:(current application's NSMakeRect(390 + layoutXOffset, layoutChildY2, 130, 28))
			tersePopup's setFrame:(current application's NSMakeRect(530 + layoutXOffset, layoutChildControlY2, 150, 28))
		else if mygameversion is "5.4" then
			colorLabel's setFrame:(current application's NSMakeRect(90 + layoutXOffset, layoutChildY1, 110, 28))
			colorPopup's setFrame:(current application's NSMakeRect(215 + layoutXOffset, layoutChildControlY1, 150, 28))
			passgoLabel's setFrame:(current application's NSMakeRect(90 + layoutXOffset, layoutChildY2, 110, 28))
			passgoPopup's setFrame:(current application's NSMakeRect(215 + layoutXOffset, layoutChildControlY2, 150, 28))
			jumpLabel's setFrame:(current application's NSMakeRect(390 + layoutXOffset, layoutChildY1, 130, 28))
			jumpPopup's setFrame:(current application's NSMakeRect(530 + layoutXOffset, layoutChildControlY1, 150, 28))
			terseLabel's setFrame:(current application's NSMakeRect(390 + layoutXOffset, layoutChildY2, 130, 28))
			tersePopup's setFrame:(current application's NSMakeRect(530 + layoutXOffset, layoutChildControlY2, 150, 28))
		else if mygameversion is "Clone III" then
			colorLabel's setFrame:(current application's NSMakeRect(90 + layoutXOffset, layoutChildY1, 110, 28))
			colorPopup's setFrame:(current application's NSMakeRect(215 + layoutXOffset, layoutChildControlY1, 150, 28))
			passgoLabel's setFrame:(current application's NSMakeRect(90 + layoutXOffset, layoutChildY2, 110, 28))
			passgoPopup's setFrame:(current application's NSMakeRect(215 + layoutXOffset, layoutChildControlY2, 150, 28))
			jumpLabel's setFrame:(current application's NSMakeRect(390 + layoutXOffset, layoutChildY1, 130, 28))
			jumpPopup's setFrame:(current application's NSMakeRect(530 + layoutXOffset, layoutChildControlY1, 150, 28))
		else if mygameversion is "DOS Tribute" then
			colorLabel's setFrame:(current application's NSMakeRect(90 + layoutXOffset, layoutChildY1, 110, 28))
			colorPopup's setFrame:(current application's NSMakeRect(215 + layoutXOffset, layoutChildControlY1, 150, 28))
			mapcharsLabel's setFrame:(current application's NSMakeRect(90 + layoutXOffset, layoutChildY2, 110, 28))
			mapcharsPopup's setFrame:(current application's NSMakeRect(215 + layoutXOffset, layoutChildControlY2, 150, 28))
			commandsLabel's setFrame:(current application's NSMakeRect(390 + layoutXOffset, layoutChildY1, 130, 28))
			commandsPopup's setFrame:(current application's NSMakeRect(530 + layoutXOffset, layoutChildControlY1, 150, 28))
			terseLabel's setFrame:(current application's NSMakeRect(390 + layoutXOffset, layoutChildY2, 130, 28))
			tersePopup's setFrame:(current application's NSMakeRect(530 + layoutXOffset, layoutChildControlY2, 150, 28))
			if my versionHasMacro() then
				macroLabel's setFrame:(current application's NSMakeRect(390 + layoutXOffset, layoutMacroY, 130, 28))
				macroField's setFrame:(current application's NSMakeRect(530 + layoutXOffset, layoutMacroY, 150, 26))
			end if
		else if mygameversion is "3.6" or mygameversion is "3.4" then
			terseLabel's setFrame:(current application's NSMakeRect(65 + layoutXOffset, layoutChildY1, 130, 28))
			tersePopup's setFrame:(current application's NSMakeRect(215 + layoutXOffset, layoutChildControlY1, 150, 28))
			jumpLabel's setFrame:(current application's NSMakeRect(390 + layoutXOffset, layoutChildY1, 130, 28))
			jumpPopup's setFrame:(current application's NSMakeRect(530 + layoutXOffset, layoutChildControlY1, 150, 28))
			askmeLabel's setFrame:(current application's NSMakeRect(65 + layoutXOffset, layoutChildY2, 130, 28))
			askmePopup's setFrame:(current application's NSMakeRect(215 + layoutXOffset, layoutChildControlY2, 150, 28))
			terminalDisplayLabel's setFrame:(current application's NSMakeRect(390 + layoutXOffset, layoutChildY2, 130, 28))
			terminalDisplayPopup's setFrame:(current application's NSMakeRect(530 + layoutXOffset, layoutChildControlY2, 150, 28))
		else if mygameversion is "5.3" then
			-- 5.3はカラー表示ではなく、4項目を2列に配置する。
			passgoLabel's setFrame:(current application's NSMakeRect(90 + layoutXOffset, layoutChildY1, 110, 28))
			passgoPopup's setFrame:(current application's NSMakeRect(215 + layoutXOffset, layoutChildControlY1, 150, 28))
			jumpLabel's setFrame:(current application's NSMakeRect(90 + layoutXOffset, layoutChildY2, 110, 28))
			jumpPopup's setFrame:(current application's NSMakeRect(215 + layoutXOffset, layoutChildControlY2, 150, 28))
			terseLabel's setFrame:(current application's NSMakeRect(390 + layoutXOffset, layoutChildY1, 130, 28))
			tersePopup's setFrame:(current application's NSMakeRect(530 + layoutXOffset, layoutChildControlY1, 150, 28))
			terminalDisplayLabel's setFrame:(current application's NSMakeRect(390 + layoutXOffset, layoutChildY2, 130, 28))
			terminalDisplayPopup's setFrame:(current application's NSMakeRect(530 + layoutXOffset, layoutChildControlY2, 150, 28))
		else if mygameversion is "5.2" then
			-- 5.4と同じ左列：上段「カラー表示」、下段「曲がり角」。
			colorLabel's setFrame:(current application's NSMakeRect(90 + layoutXOffset, layoutChildY1, 110, 28))
			colorPopup's setFrame:(current application's NSMakeRect(215 + layoutXOffset, layoutChildControlY1, 150, 28))
			passgoLabel's setFrame:(current application's NSMakeRect(90 + layoutXOffset, layoutChildY2, 110, 28))
			passgoPopup's setFrame:(current application's NSMakeRect(215 + layoutXOffset, layoutChildControlY2, 150, 28))
			terseLabel's setFrame:(current application's NSMakeRect(390 + layoutXOffset, layoutChildY1, 130, 28))
			tersePopup's setFrame:(current application's NSMakeRect(530 + layoutXOffset, layoutChildControlY1, 150, 28))
			askmeLabel's setFrame:(current application's NSMakeRect(390 + layoutXOffset, layoutChildY2, 130, 28))
			askmePopup's setFrame:(current application's NSMakeRect(530 + layoutXOffset, layoutChildControlY2, 150, 28))
		else if mygameversion is "Clone II" then
			jumpLabel's setFrame:(current application's NSMakeRect(90 + layoutXOffset, layoutChildY1, 110, 28))
			jumpPopup's setFrame:(current application's NSMakeRect(215 + layoutXOffset, layoutChildControlY1, 150, 28))
			terminalDisplayLabel's setFrame:(current application's NSMakeRect(390 + layoutXOffset, layoutChildY1, 130, 28))
			terminalDisplayPopup's setFrame:(current application's NSMakeRect(530 + layoutXOffset, layoutChildControlY1, 150, 28))
		else if mygameversion is "クローン２" then
			colorLabel's setFrame:(current application's NSMakeRect(90 + layoutXOffset, layoutChildY1, 110, 28))
			colorPopup's setFrame:(current application's NSMakeRect(215 + layoutXOffset, layoutChildControlY1, 150, 28))
			passgoLabel's setFrame:(current application's NSMakeRect(90 + layoutXOffset, layoutChildY2, 110, 28))
			passgoPopup's setFrame:(current application's NSMakeRect(215 + layoutXOffset, layoutChildControlY2, 150, 28))
			jumpLabel's setFrame:(current application's NSMakeRect(390 + layoutXOffset, layoutChildY1, 130, 28))
			jumpPopup's setFrame:(current application's NSMakeRect(530 + layoutXOffset, layoutChildControlY1, 150, 28))
		end if
	end if
	
	if tombstoneButton is not missing value then
		if mygameversion is "5.4" or mygameversion is "Hybrid" or mygameversion is "5.3" then
			tombstoneButton's setEnabled:true
		else
			tombstoneButton's setEnabled:false
		end if
	end if
	
	if nameField is not missing value then
		nameField's setStringValue:myname
	end if
	if fruitField is not missing value then
		fruitField's setStringValue:myfruit
	end if
end refreshMainWindowControls

on textFieldChanged:sender
	-- Main-window fields obey each game's ROGUEOPTS and display limits.
	if sender is nameField or sender is fruitField or sender is macroField then
		set settingName to "name"
		if sender is fruitField then set settingName to "fruit"
		if sender is macroField then set settingName to "macro"
		set enteredText to sender's stringValue() as text
		if enteredText is not "" and not (my allOptionsValidText(enteredText, settingName)) then
			display dialog (my labelText("この版の文字数制限を超えているか、使用できない文字が含まれています。", "This value exceeds the selected game's limits or contains unsupported characters.")) buttons {"OK"} default button "OK" with icon caution
			if settingName is "name" then
				sender's setStringValue:myname
			else if settingName is "fruit" then
				sender's setStringValue:myfruit
			else
				sender's setStringValue:mymacro
			end if
			return
		end if
	end if
	my markCurrentVersionEdited()
	my updateSettingsFromControls()
	if sender is macroField then
		set gamemode to "細かく設定"
	end if
	my writeCurrentSettings()
	my refreshMainWindowControls()
end textFieldChanged:

on settingChanged:sender
	if sender is versionPopup then
		my updateSettingsFromControlsExceptVersion()
		my saveVersionSettings(mygameversion)
		
		set mygameversion to versionPopup's titleOfSelectedItem() as string
		my applyGameVersionSettings()
		my loadVersionSettings(mygameversion)
		my applyGameVersionSettings()
		my syncFruitForLanguage()
		
		my writeCurrentSettings()
		my refreshMainWindowControls()
		return
	end if
	
	if sender is terminalDisplayPopup then
		if mygameversion is "3.4" or mygameversion is "3.6" or mygameversion is "5.3" or mygameversion is "Clone II" then
			set myterminaldisplay to my internalTerminalDisplay(terminalDisplayPopup's titleOfSelectedItem() as string)
			my writeCurrentSettings()
		end if
		my refreshMainWindowControls()
		return
	end if
	
	my markCurrentVersionEdited()
	my updateSettingsFromControls()
	
	if sender is modePopup then
		my applyModePreset()
	else if sender is colorPopup or sender is tersePopup or sender is passgoPopup or sender is jumpPopup or sender is askmePopup or sender is mapcharsPopup or sender is monsterPopup or sender is commandsPopup then
		set gamemode to "細かく設定"
	end if
	
	my writeCurrentSettings()
	my refreshMainWindowControls()
end settingChanged:

on resetButtonClicked:sender
	my markCurrentVersionEdited()
	set resetTag to sender's tag() as integer
	
	if resetTag is 1 then
		set myname to do shell script "finger $(whoami) | grep Name | awk -F'Name: ' '{print $2}'"
		nameField's setStringValue:myname
	else if resetTag is 2 then
		set myfruit to my defaultFruitForCurrentLanguage()
		fruitField's setStringValue:myfruit
	end if
	
	my writeCurrentSettings()
	my refreshMainWindowControls()
end resetButtonClicked:

on updateSettingsFromControlsExceptVersion()
	if languagePopup is not missing value then
		set mylanguage to languagePopup's titleOfSelectedItem() as string
	end if
	
	my applyLanguageSettings()
	my applyGameVersionSettings()
	
	if modePopup is not missing value then
		set gamemode to my internalMode(modePopup's titleOfSelectedItem() as string)
	end if
	
	if colorPopup is not missing value then
		if my versionHasColor() then
			set mycolor to my internalColor(colorPopup's titleOfSelectedItem() as string)
		end if
	end if
	
	if tersePopup is not missing value then
		if my versionHasTerse() then
			set myterse to my internalTerse(tersePopup's titleOfSelectedItem() as string)
		end if
	end if
	
	if passgoPopup is not missing value then
		if my versionHasPassgo() then
			set mypassgo to my internalPassgo(passgoPopup's titleOfSelectedItem() as string)
		end if
	end if
	
	if jumpPopup is not missing value then
		if my versionHasJump() then
			set myjump to my internalJump(jumpPopup's titleOfSelectedItem() as string)
		end if
	end if
	if askmePopup is not missing value then
		if my versionHasAskme() then
			set myaskme to my internalAskme(askmePopup's titleOfSelectedItem() as string)
		end if
	end if
	
	if mapcharsPopup is not missing value then
		if my versionHasMapChars() then
			set mymapchars to my internalMapChars(mapcharsPopup's titleOfSelectedItem() as string)
		end if
	end if
	
	if monsterPopup is not missing value then
		if my versionHasMonster() then
			set mymonster to my internalMonster(monsterPopup's titleOfSelectedItem() as string)
		end if
	end if
	
	if commandsPopup is not missing value then
		if my versionHasCommands() then
			set mycommands to my internalCommands(commandsPopup's titleOfSelectedItem() as string)
		end if
	end if
	
	if macroField is not missing value then
		if my versionHasMacro() then
			set mymacro to macroField's stringValue() as string
			if mymacro is "" then
				set mymacro to "v"
				macroField's setStringValue:mymacro
			end if
		end if
	end if
	
	if fontPopup is not missing value then
		set myfont to my internalFont(fontPopup's titleOfSelectedItem() as string)
	end if
	
	if nameField is not missing value then
		set myname to nameField's stringValue() as string
		if myname is "" then
			set myname to do shell script "finger $(whoami) | grep Name | awk -F'Name: ' '{print $2}'"
		end if
	end if
	
	if fruitField is not missing value then
		set myfruit to fruitField's stringValue() as string
		if myfruit is "" then
			set myfruit to my defaultFruitForCurrentLanguage()
		end if
	end if
	
	if my isClassicOnlyVersion() and gamemode is "モダン" then
		set gamemode to "クラシック"
	end if
	if my isJapaneseOnlyVersion() then
		set mylanguage to "日本語"
	end if
	
	my enforceClassicJumpDefaults()
	
	my syncFruitForLanguage()
	my applyGameVersionSettings()
end updateSettingsFromControlsExceptVersion

on updateSettingsFromControls()
	if versionPopup is not missing value then
		set mygameversion to versionPopup's titleOfSelectedItem() as string
	end if
	
	if languagePopup is not missing value then
		set mylanguage to languagePopup's titleOfSelectedItem() as string
	end if
	
	my applyLanguageSettings()
	my applyGameVersionSettings()
	
	if modePopup is not missing value then
		set gamemode to my internalMode(modePopup's titleOfSelectedItem() as string)
	end if
	
	if colorPopup is not missing value then
		if my versionHasColor() then
			set mycolor to my internalColor(colorPopup's titleOfSelectedItem() as string)
		end if
	end if
	
	if tersePopup is not missing value then
		if my versionHasTerse() then
			set myterse to my internalTerse(tersePopup's titleOfSelectedItem() as string)
		end if
	end if
	
	if passgoPopup is not missing value then
		if my versionHasPassgo() then
			set mypassgo to my internalPassgo(passgoPopup's titleOfSelectedItem() as string)
		end if
	end if
	
	if jumpPopup is not missing value then
		if my versionHasJump() then
			set myjump to my internalJump(jumpPopup's titleOfSelectedItem() as string)
		end if
	end if
	if askmePopup is not missing value then
		if my versionHasAskme() then
			set myaskme to my internalAskme(askmePopup's titleOfSelectedItem() as string)
		end if
	end if
	
	if mapcharsPopup is not missing value then
		if my versionHasMapChars() then
			set mymapchars to my internalMapChars(mapcharsPopup's titleOfSelectedItem() as string)
		end if
	end if
	
	if monsterPopup is not missing value then
		if my versionHasMonster() then
			set mymonster to my internalMonster(monsterPopup's titleOfSelectedItem() as string)
		end if
	end if
	
	if commandsPopup is not missing value then
		if my versionHasCommands() then
			set mycommands to my internalCommands(commandsPopup's titleOfSelectedItem() as string)
		end if
	end if
	
	if macroField is not missing value then
		if my versionHasMacro() then
			set mymacro to macroField's stringValue() as string
			if mymacro is "" then
				set mymacro to "v"
				macroField's setStringValue:mymacro
			end if
		end if
	end if
	
	if fontPopup is not missing value then
		set myfont to my internalFont(fontPopup's titleOfSelectedItem() as string)
	end if
	
	if nameField is not missing value then
		set myname to nameField's stringValue() as string
		if myname is "" then
			set myname to do shell script "finger $(whoami) | grep Name | awk -F'Name: ' '{print $2}'"
		end if
	end if
	
	if fruitField is not missing value then
		set myfruit to fruitField's stringValue() as string
		if myfruit is "" then
			set myfruit to my defaultFruitForCurrentLanguage()
		end if
	end if
	
	if my isClassicOnlyVersion() and gamemode is "モダン" then
		set gamemode to "クラシック"
	end if
	if my isJapaneseOnlyVersion() then
		set mylanguage to "日本語"
	end if
	
	my enforceClassicJumpDefaults()
	
	my syncFruitForLanguage()
	my applyGameVersionSettings()
end updateSettingsFromControls

on applyModePreset()
	if my isClassicOnlyVersion() and gamemode is "モダン" then
		set gamemode to "クラシック"
	end if
	
	if mygameversion is "Hybrid" then
		if gamemode is "5.4" then
			set mycolor to "カラー"
			set mymapchars to "基本"
			set mymonster to "5.4"
			set mymacro to "5s"
			set myterse to "ふつう"
		else if gamemode is "5.2" then
			set mycolor to "モノクロ"
			set mymapchars to "基本"
			set mymonster to "5.2"
			set mymacro to "5s"
			set myterse to "ふつう"
		else if gamemode is "DOS 1.48" then
			set mycolor to "カラー"
			set mymapchars to "拡張"
			set mymonster to "DOS 1.48"
			set mymacro to "v"
			set myterse to "ふつう"
		end if
	else if gamemode is "モダン" then
		if mygameversion is "3.6" or mygameversion is "3.4" then
			set myterse to "ふつう"
			set myjump to "False"
			set myaskme to "True"
		else if mygameversion is "5.3" then
			set mypassgo to "止まらない"
			set myjump to "False"
			set myterse to "ふつう"
		else if mygameversion is "5.2" then
			set mycolor to "カラー"
			set mypassgo to "止まらない"
			set myterse to "ふつう"
			set myaskme to "True"
		else if mygameversion is "DOS Tribute" then
			set mycolor to "カラー"
			set mymapchars to "拡張"
			set mycommands to "5.4風"
			set mymacro to "v"
			set myterse to "ふつう"
		else if mygameversion is "Clone III" or mygameversion is "クローン２" then
			set mycolor to "カラー"
			set mypassgo to "止まらない"
			set myjump to "False"
		else
			set mycolor to "カラー"
			set myterse to "ふつう"
			set mypassgo to "止まらない"
			set myjump to "False"
		end if
	else if gamemode is "クラシック" then
		if mygameversion is "3.6" or mygameversion is "3.4" then
			set myterse to "ふつう"
			set myjump to "False"
			set myaskme to "False"
		else if mygameversion is "5.3" then
			set mypassgo to "止まる"
			set myjump to "False"
			set myterse to "ふつう"
		else if mygameversion is "5.2" then
			set mycolor to "モノクロ"
			set mypassgo to "止まる"
			set myterse to "ふつう"
			set myaskme to "False"
		else if mygameversion is "Clone II" then
			set myjump to "True"
		else if mygameversion is "Clone III" or mygameversion is "クローン２" then
			set mycolor to "モノクロ"
			set mypassgo to "止まる"
			set myjump to "True"
		else if mygameversion is "DOS Tribute" then
			set mycolor to "カラー"
			set mymapchars to "拡張"
			set mycommands to "DOS 1.48風"
			set mymacro to "v"
			set myterse to "ふつう"
		else
			set mycolor to "モノクロ"
			set myterse to "ふつう"
			set mypassgo to "止まる"
			set myjump to "False"
		end if
	end if
	my enforceClassicJumpDefaults()
end applyModePreset

on versionSettingsPrefix(v)
	if v is "5.4" then
		return "SavedVersion54"
	else if v is "Hybrid" then
		return "SavedVersionHybrid"
	else if v is "Clone III" then
		return "SavedVersionCloneIII"
	else if v is "DOS Tribute" then
		return "SavedVersionDOS148"
	else if v is "3.6" then
		return "SavedVersion36"
	else if v is "3.4" then
		return "SavedVersion34"
	else if v is "5.3" then
		return "SavedVersion53"
	else if v is "5.2" then
		return "SavedVersion52"
	else if v is "Clone II" then
		return "SavedVersionCloneII"
	else if v is "クローン２" then
		return "SavedVersionClone2Ja"
	else
		return "SavedVersion54"
	end if
end versionSettingsPrefix

on defaultModeForVersion(v)
	if v is "Hybrid" then
		return "5.4"
	else if v is "Clone II" then
		return "クラシック"
	else
		return "モダン"
	end if
end defaultModeForVersion

on enforceClassicJumpDefaults()
	if gamemode is "クラシック" then
		if mygameversion is "3.6" or mygameversion is "3.4" then
			set myjump to "False"
		end if
	end if
end enforceClassicJumpDefaults

on defaultColorForVersion(v)
	return "カラー"
end defaultColorForVersion

on defaultTerseForVersion(v)
	return "ふつう"
end defaultTerseForVersion

on defaultPassgoForVersion(v)
	return "止まらない"
end defaultPassgoForVersion

on defaultJumpForVersion(v)
	if v is "5.4" or v is "Clone III" or v is "3.6" or v is "5.2" or v is "3.4" or v is "5.3" or v is "クローン２" then
		return "False"
	else
		return "True"
	end if
end defaultJumpForVersion


on defaultAskmeForVersion(v)
	-- 3.6 / 5.2の既定モードはモダン。クラシックではプリセット側で無効化する。
	if v is "3.6" or v is "5.2" or v is "3.4" then
		return "True"
	else
		return "False"
	end if
end defaultAskmeForVersion
on defaultLanguageForVersion(v)
	if v is "クローン２" then
		return "日本語"
	else
		if mylanguage is "English" then
			return "English"
		else
			return "日本語"
		end if
	end if
end defaultLanguageForVersion

on defaultMonsterForVersion(v)
	return "5.4"
end defaultMonsterForVersion

on defaultMapCharsForVersion(v)
	if v is "Hybrid" then
		return "基本"
	else
		return "拡張"
	end if
end defaultMapCharsForVersion

on defaultCommandsForVersion(v)
	return "5.4風"
end defaultCommandsForVersion

on defaultMacroForVersion(v)
	if v is "Hybrid" then
		return "5s"
	else
		return "v"
	end if
end defaultMacroForVersion

on loadVersionSettings(v)
	set settingsPrefix to my versionSettingsPrefix(v)
	
	set gamemode to my readDefaults(settingsPrefix & "_gamemode", my defaultModeForVersion(v))
	set mylanguage to my readDefaults(settingsPrefix & "_mylanguage", my defaultLanguageForVersion(v))
	set mycolor to my readDefaults(settingsPrefix & "_mycolor", my defaultColorForVersion(v))
	set myterse to my readDefaults(settingsPrefix & "_myterse", my defaultTerseForVersion(v))
	set mypassgo to my readDefaults(settingsPrefix & "_mypassgo", my defaultPassgoForVersion(v))
	set myjump to my readDefaults(settingsPrefix & "_myjump", my defaultJumpForVersion(v))
	set myaskme to my readDefaults(settingsPrefix & "_myaskme", my defaultAskmeForVersion(v))
	set mymapchars to my readDefaults(settingsPrefix & "_mymapchars", my defaultMapCharsForVersion(v))
	set mymonster to my readDefaults(settingsPrefix & "_mymonster", my defaultMonsterForVersion(v))
	set mycommands to my readDefaults(settingsPrefix & "_mycommands", my defaultCommandsForVersion(v))
	set mymacro to my readDefaults(settingsPrefix & "_mymacro", my defaultMacroForVersion(v))
	set myterminaldisplay to my readDefaults(settingsPrefix & "_terminalDisplay", "normal")
	if v is not "3.4" and v is not "3.6" and v is not "5.3" and v is not "Clone II" then set myterminaldisplay to "normal"
	if myterminaldisplay is not in {"normal", "white", "green", "amber"} then set myterminaldisplay to "normal"
	
	if v is "Hybrid" then
		if gamemode is "モダン" then
			set gamemode to "5.4"
		else if gamemode is "クラシック" then
			set gamemode to "細かく設定"
		else if gamemode is not "5.4" and gamemode is not "5.2" and gamemode is not "DOS 1.48" and gamemode is not "細かく設定" then
			set gamemode to "5.4"
		end if
	end if
	
	if v is "Clone II" then
		if mylanguage is not "English" then set mylanguage to "日本語"
		if gamemode is "モダン" then set gamemode to "クラシック"
	else if v is "3.6" or v is "5.2" or v is "3.4" then
		if mylanguage is not "English" then
			set mylanguage to "日本語"
		end if
	else if v is "クローン２" then
		set mylanguage to "日本語"
	else
		if mylanguage is not "English" then
			set mylanguage to "日本語"
		end if
	end if
	
	if mycolor is not "カラー" and mycolor is not "モノクロ" then
		set mycolor to my defaultColorForVersion(v)
	end if
	if myterse is not "短くする" and myterse is not "ふつう" then
		set myterse to my defaultTerseForVersion(v)
	end if
	if mypassgo is not "止まらない" and mypassgo is not "止まる" then
		set mypassgo to my defaultPassgoForVersion(v)
	end if
	if myjump is not "False" and myjump is not "True" then
		set myjump to my defaultJumpForVersion(v)
	end if
	if myaskme is not "False" then
		set myaskme to "True"
	end if
	if mymapchars is not "基本" then
		set mymapchars to "拡張"
	end if
	if mymonster is not "5.4" and mymonster is not "5.2" and mymonster is not "DOS 1.48" then
		set mymonster to my defaultMonsterForVersion(v)
	end if
	if mycommands is not "DOS 1.48風" then
		set mycommands to "5.4風"
	end if
	
	-- 3.6 / 5.2では保存済みモードのプリセットを再適用し、
	-- askmeなどの設定と起動オプションの不一致を防ぐ。
	-- 5.2のカラー設定とHybridの既存処理も維持する。
	-- 「細かく設定」では個別の保存値をそのまま使用する。
	if (v is "5.4" or v is "Hybrid" or v is "3.6" or v is "5.2" or v is "3.4") and gamemode is not "細かく設定" then
		my applyModePreset()
	end if
	my enforceClassicJumpDefaults()
	-- この起動中にGUIで変更したバージョンへは、外部設定を再適用しない。
	if externalRogueOpts is not "" and v is not in externallyEditedVersions then
		my applyExternalOptionsForVersion()
	end if
	-- 各バージョンに入った時点の実効値を記録。別アプリの更新はここでは書き戻さない。
	set loadedVersionForSave to v
	set loadedVersionValues to my versionSettingsValues()
end loadVersionSettings

-- 保存する項目の順序はCUI版の game_setting_suffix() と同じ。
on versionSettingSuffixes()
	return {"gamemode", "mylanguage", "mycolor", "myterse", "mypassgo", "myjump", "myaskme", "mymapchars", "mymonster", "mycommands", "mymacro", "terminalDisplay"}
end versionSettingSuffixes

on versionSettingsValues()
	return {gamemode, mylanguage, mycolor, myterse, mypassgo, myjump, myaskme, mymapchars, mymonster, mycommands, mymacro, myterminaldisplay}
end versionSettingsValues

on sharedSettingsValues()
	return {myname, myfruit, myfont, mygameversion, mywizardmode}
end sharedSettingsValues

on sharedSettingKeys()
	return {"Savedmyname", "Savedmyfruit", "Savedmyfont", "Savedmygameversion", "Savedmywizardmode"}
end sharedSettingKeys

on saveVersionSettings(v)
	-- 他バージョンの値を一括保存しない。変更なしなら保存キーに触れない。
	if v is not loadedVersionForSave then return
	set nowValues to my versionSettingsValues()
	set oldValues to loadedVersionValues
	if (count of oldValues) is not (count of nowValues) then
		set loadedVersionValues to nowValues
		return
	end if
	set suffixes to my versionSettingSuffixes()
	set settingsPrefix to my versionSettingsPrefix(v)
	repeat with i from 1 to count of suffixes
		set previousValue to item i of oldValues as text
		set selectedValue to item i of nowValues as text
		if selectedValue is not previousValue then
			set suffixText to item i of suffixes as text
			my writeDefaults(settingsPrefix & "_" & suffixText, selectedValue)
			-- 旧GUI版向けの共通フォールバックも変更された項目だけ更新。
			if suffixText is "gamemode" then
				my writeDefaults("Savedgamemode", selectedValue)
			else if suffixText is not "terminalDisplay" then
				my writeDefaults("Saved" & suffixText, selectedValue)
			end if
			set item i of oldValues to selectedValue
		end if
	end repeat
	set loadedVersionValues to oldValues
end saveVersionSettings

on writeCurrentSettings()
	my saveVersionSettings(mygameversion)
	set currentSharedValues to my sharedSettingsValues()
	set previousSharedValues to sharedValuesForSave
	if (count of previousSharedValues) is not (count of currentSharedValues) then
		set sharedValuesForSave to currentSharedValues
		return
	end if
	set prefsKeys to my sharedSettingKeys()
	repeat with i from 1 to count of prefsKeys
		set previousValue to item i of previousSharedValues as text
		set selectedValue to item i of currentSharedValues as text
		if selectedValue is not previousValue then
			my writeDefaults((item i of prefsKeys as text), selectedValue)
			set item i of previousSharedValues to selectedValue
		end if
	end repeat
	set sharedValuesForSave to previousSharedValues
end writeCurrentSettings

on recreateMainWindow()
	my writeCurrentSettings()
	
	if mainWindow is not missing value then
		mainWindow's setDelegate:(missing value)
		mainWindow's |close|()
		set mainWindow to missing value
	end if
	
	run me
end recreateMainWindow

on wizardKeyAction:sender
	if mywizardmode is "on" then
		my saveVersionSettings(mygameversion)
		set mywizardmode to "off"
		if mygameversion is not "5.4" and mygameversion is not "Clone III" and mygameversion is not "DOS Tribute" and mygameversion is not "3.6" and mygameversion is not "5.2" and mygameversion is not "3.4" then
			set mygameversion to "5.4"
			my loadVersionSettings(mygameversion)
		end if
		my applyGameVersionSettings()
		my writeCurrentSettings()
		if mylanguage is "English" then
			display dialog "not wizard any more" buttons {"OK"} default button "OK"
		else
			display dialog "もはや、魔法使いではない。" buttons {"OK"} default button "OK"
		end if
		my refreshMainWindowControls()
	else
		if mylanguage is "English" then
			set wizardReply to display dialog "wizard's Password:" default answer "" buttons {"OK"} default button "OK"
		else
			set wizardReply to display dialog "魔法使いの合言葉は？" default answer "" buttons {"OK"} default button "OK"
		end if
		if text returned of wizardReply is "cute,huh" or text returned of wizardReply is "bathtub" or text returned of wizardReply is "nandesuka?" or text returned of wizardReply is "snortwuf" or text returned of wizardReply is "frobble" then
			set mywizardmode to "on"
			-- Immediately switch the 5.4 executable without requiring an app restart.
			my applyGameVersionSettings()
			my writeCurrentSettings()
			if mylanguage is "English" then
				display dialog "you are suddenly as smart as Ken Arnold before dungeon" buttons {"OK"} default button "OK"
			else
				display dialog "あなたは洞窟の前で、突然ケン・アーノルドのように賢くなった。" buttons {"OK"} default button "OK"
			end if
			my refreshMainWindowControls()
		else
			if mylanguage is "English" then
				display dialog "sorry" buttons {"OK"} default button "OK"
			else
				display dialog "残念でした。" buttons {"OK"} default button "OK"
			end if
		end if
	end if
end wizardKeyAction:

-- ============================================================
-- メニューバーの「ウインドウを閉じる」が押された時の処理
-- ============================================================
on menuCloseAction:sender
	if mainWindow is not missing value then
		mainWindow's |close|()
		set mainWindow to missing value
	end if
	my quitLauncher()
end menuCloseAction:

-- ============================================================
-- 赤色クローズボタンが押された時の処理
-- ============================================================
on windowShouldClose:sender
	if mainWindow is not missing value then
		mainWindow's |close|()
		set mainWindow to missing value
	end if
	my quitLauncher()
	return true
end windowShouldClose:

-- ============================================================
-- ボタンが押された時の処理
-- ============================================================
on buttonClicked:sender
	set actionTag to sender's tag() as integer
	
	my updateSettingsFromControls()
	if actionTag is in {101, 104} then
		if not (my allOptionsValidText(myname, "name")) or not (my allOptionsValidText(myfruit, "fruit")) then
			display dialog (my labelText("プレイヤー名・果物名がゲーム本体の文字数制限を超えているか、使用できない文字を含んでいます。詳細設定で修正してください。", "Player name or fruit exceeds this game's limits or contains unsupported characters. Please correct it in Advanced Options.")) buttons {"OK"} default button "OK" with icon caution
			return
		end if
		if my versionHasMacro() and not (my allOptionsValidText(mymacro, "macro")) then
			display dialog (my labelText("この版のマクロには長すぎる文字列や実行キー x を指定できません。", "This game's macro cannot contain overlong input or the x execution key.")) buttons {"OK"} default button "OK" with icon caution
			return
		end if
	end if
	my writeCurrentSettings()
	-- 新規開始／セーブ再開／墓標表示では、押された時点のシェル設定から
	-- GUI未対応オプションだけを更新する。画面で選択した値は変更しない。
	-- スコア表示・案内書表示には追加オプションが不要なので読み直さない。
	if actionTag is 101 or actionTag is 102 or actionTag is 104 then
		set externalRogueOpts to my readExternalRogueOpts()
	end if
	my setoption()
	
	if mainWindow is not missing value then
		mainWindow's setDelegate:(missing value)
		mainWindow's |close|()
		set mainWindow to missing value
	end if
	
	try
		my executeAction(actionTag)
	on error errMsg number errNum
		if errNum is not -128 then
			display dialog "Rogueの起動処理でエラーが発生しました。" & return & return & errMsg buttons {"OK"} default button "OK" with icon caution
			run me
		end if
	end try
end buttonClicked:

-- ============================================================
-- 分岐処理ハンドラ
-- ============================================================
on executeAction(actionTag)
	activate
	
	-- Clone II / III: 新規・再開・スコア表示より先に標準ファイル名を移行する。
	if mygameversion is "Clone II" or mygameversion is "Clone III" then
		if actionTag is 101 or actionTag is 102 or actionTag is 103 then
			my migrateCloneFiles()
		end if
	end if
	
	-- DOS Tribute は、ゲーム起動・再開・スコア表示より先に旧ファイルを引き継ぐ。
	-- 初回起動時に新しい空のスコアファイルが生成されることを避ける。
	if mygameversion is "DOS Tribute" then
		if actionTag is 101 or actionTag is 102 or actionTag is 103 then
			my migrateDOSTributeFiles()
		end if
	end if
	
	if actionTag is 101 then
		my startgame("", "")
		my quitLauncher()
		
	else if actionTag is 102 then
		-- 標準／CUIで個別指定したセーブが存在しても、別ファイルを選べるようにする。
		set chosenSavePath to my chooseResumeSavePath()
		if chosenSavePath is "" then
			run me
			error number -128
		end if
		set resumearg to quoted form of chosenSavePath
		
		-- 再開時はセーブ内のゲーム設定を優先し、従来どおり言語だけを渡す。
		set rogueopts to my rogueOptsEnv("")
		set resumeopts to my buildRogueOpts()
		my startgame(resumearg, resumeopts)
		my quitLauncher()
		
	else if actionTag is 103 then
		my showScores()
		
	else if actionTag is 104 then
		my showTombstone()
		
	else if actionTag is 105 then
		if mygameversion is "Clone III" then
			open location "https://leopard-gecko.github.io/jrogue/guide.html?version=clone3"
		else if mygameversion is "DOS Tribute" then
			open location "https://leopard-gecko.github.io/jrogue/guide.html?version=dos148"
		else if mygameversion is "Hybrid" then
			open location "https://leopard-gecko.github.io/jrogue/guide.html?version=hybrid"
		else if mygameversion is "3.6" then
			open location "https://leopard-gecko.github.io/jrogue/guide.html?version=36"
		else if mygameversion is "3.4" then
			open location "https://leopard-gecko.github.io/jrogue/guide.html?version=34"
		else if mygameversion is "5.3" then
			open location "https://leopard-gecko.github.io/jrogue/guide.html?version=53"
		else if mygameversion is "5.2" then
			open location "https://leopard-gecko.github.io/jrogue/guide.html?version=52"
		else if mygameversion is "Clone II" then
			open location "https://leopard-gecko.github.io/jrogue/guide.html?version=clone2"
		else if mygameversion is "クローン２" then
			open location "https://leopard-gecko.github.io/jrogue/guide.html?version=clone2j"
		else
			open location "https://leopard-gecko.github.io/jrogue/guide.html?version=54"
		end if
		run me
	else
		display dialog "未知の操作です。actionTag = " & (actionTag as string) buttons {"OK"} default button "OK" with icon caution
		run me
	end if
end executeAction

-- ============================================================
-- Clone II / III: 第3段階。既存データを新しい標準名へ安全に複写する。
-- 元ファイルは残し、再開で .save が消費されても再複写しない。
-- ============================================================
on migrateCloneFiles()
	if mygameversion is not "Clone II" and mygameversion is not "Clone III" then return
	
	set dataDir to my gameDataDir()
	if mygameversion is "Clone II" then
		set legacyPrefix to "rogueclone2"
		set modernPrefix to "rogue-c2"
		set extensionList to "save scores esave screen"
	else
		set legacyPrefix to "rogue-clone"
		set modernPrefix to "rogue-c3"
		set extensionList to "save scores"
	end if
	
	-- 同一ディレクトリで一時複写し、lnで新名称を排他的に確保する。
	-- コピー済みの印は拡張子ごとに保持。旧ファイルは削除しない。
	set migrationScript to "set -eu" & linefeed & ¬
		"dir=" & quoted form of dataDir & linefeed & ¬
		"old_prefix=" & quoted form of legacyPrefix & linefeed & ¬
		"new_prefix=" & quoted form of modernPrefix & linefeed & ¬
		"extensions=" & quoted form of extensionList & linefeed & ¬
		"mkdir -p \"$dir\"" & linefeed & ¬
		"for ext in $extensions; do" & linefeed & ¬
		"  old=\"$dir/$old_prefix.$ext\"" & linefeed & ¬
		"  new=\"$dir/$new_prefix.$ext\"" & linefeed & ¬
		"  marker=\"$dir/.$new_prefix-migrated-$ext\"" & linefeed & ¬
		"  if [ -e \"$marker\" ] || [ -L \"$marker\" ]; then continue; fi" & linefeed & ¬
		"  if [ -L \"$old\" ]; then printf \"SKIPPED_LINK:%s\\n\" \"$ext\"; continue; fi" & linefeed & ¬
		"  if [ ! -f \"$old\" ]; then continue; fi" & linefeed & ¬
		"  if [ -e \"$new\" ] || [ -L \"$new\" ]; then" & linefeed & ¬
		"    if [ -f \"$new\" ] && [ ! -L \"$new\" ] && cmp -s \"$old\" \"$new\"; then" & linefeed & ¬
		"      : > \"$marker\"" & linefeed & ¬
		"      printf \"SAME:%s\\n\" \"$ext\"" & linefeed & ¬
		"    else" & linefeed & ¬
		"      printf \"CONFLICT:%s\\n\" \"$ext\"" & linefeed & ¬
		"    fi" & linefeed & ¬
		"    continue" & linefeed & ¬
		"  fi" & linefeed & ¬
		"  tmp=$(mktemp \"$dir/.$new_prefix-migrate-$ext.XXXXXX\")" & linefeed & ¬
		"  if ! cp -p \"$old\" \"$tmp\"; then" & linefeed & ¬
		"    rm -f \"$tmp\"" & linefeed & ¬
		"    echo \"Clone file migration failed during copy\" >&2" & linefeed & ¬
		"    exit 1" & linefeed & ¬
		"  fi" & linefeed & ¬
		"  if ln \"$tmp\" \"$new\" 2>/dev/null; then" & linefeed & ¬
		"    : > \"$marker\"" & linefeed & ¬
		"    printf \"COPIED:%s\\n\" \"$ext\"" & linefeed & ¬
		"  elif [ -e \"$new\" ] || [ -L \"$new\" ]; then" & linefeed & ¬
		"    printf \"CONFLICT:%s\\n\" \"$ext\"" & linefeed & ¬
		"  else" & linefeed & ¬
		"    rm -f \"$tmp\"" & linefeed & ¬
		"    echo \"Clone file migration failed during link\" >&2" & linefeed & ¬
		"    exit 1" & linefeed & ¬
		"  fi" & linefeed & ¬
		"  rm -f \"$tmp\"" & linefeed & ¬
		"done"
	
	set migrationResult to do shell script migrationScript
	if migrationResult contains "CONFLICT:" or migrationResult contains "SKIPPED_LINK:" then
		if mylanguage is "English" then
			set warningText to "Clone II/III data need manual review. Conflicting old and new files were not overwritten or merged; symbolic-link source files were not copied." & return & return & "Folder:" & return & dataDir & return & return & "Details:" & return & migrationResult & return & return & "Cancel to review the files before playing."
			set replyText to display dialog warningText buttons {"Cancel", "Continue with current data"} default button "Cancel" cancel button "Cancel" with icon caution
		else
			set warningText to "Clone II／IIIの旧ファイルと新ファイルに競合、またはシンボリックリンクが見つかりました。ファイルは上書き・統合していません。" & return & return & "保存先：" & return & dataDir & return & return & "詳細：" & return & migrationResult & return & return & "内容を確認する場合は［キャンセル］を選んでください。"
			set replyText to display dialog warningText buttons {"キャンセル", "現在のデータで続行"} default button "キャンセル" cancel button "キャンセル" with icon caution
		end if
	end if
end migrateCloneFiles

-- ============================================================
-- DOS Tribute: 旧 rogue148 データから rogue-dos への一度限りの移行
-- ============================================================
on migrateDOSTributeFiles()
	if mygameversion is not "DOS Tribute" then return
	
	set dataDir to my gameDataDir()
	-- 旧ファイルを直接移動・上書きせず、同一ディレクトリ内の一時ファイルに複写し、
	-- ハードリンクで新しい名前を原子的に確保する。完了後も旧ファイルは残す。
	-- save は再開後に新ファイルが消えても再移行されないよう、個別の印を残す。
	set migrationScript to "set -eu" & linefeed & ¬
		"dir=" & quoted form of dataDir & linefeed & ¬
		"mkdir -p \"$dir\"" & linefeed & ¬
		"for ext in save scr; do" & linefeed & ¬
		"  old=\"$dir/rogue148.$ext\"" & linefeed & ¬
		"  new=\"$dir/rogue-dos.$ext\"" & linefeed & ¬
		"  marker=\"$dir/.rogue-dos-migrated-$ext\"" & linefeed & ¬
		"  if [ -f \"$old\" ] && [ ! -e \"$marker\" ]; then" & linefeed & ¬
		"    if [ -e \"$new\" ] || [ -L \"$new\" ]; then" & linefeed & ¬
		"      if [ -f \"$new\" ] && cmp -s \"$old\" \"$new\"; then" & linefeed & ¬
		"        : > \"$marker\"" & linefeed & ¬
		"      else" & linefeed & ¬
		"        printf 'CONFLICT:%s\\n' \"$ext\"" & linefeed & ¬
		"      fi" & linefeed & ¬
		"    else" & linefeed & ¬
		"      tmp=$(mktemp \"$dir/.rogue-dos-migrate-$ext.XXXXXX\")" & linefeed & ¬
		"      if cp -p \"$old\" \"$tmp\"; then" & linefeed & ¬
		"        if ln \"$tmp\" \"$new\" 2>/dev/null; then" & linefeed & ¬
		"          : > \"$marker\"" & linefeed & ¬
		"          printf 'COPIED:%s\\n' \"$ext\"" & linefeed & ¬
		"        elif [ -e \"$new\" ] || [ -L \"$new\" ]; then" & linefeed & ¬
		"          printf 'CONFLICT:%s\\n' \"$ext\"" & linefeed & ¬
		"        else" & linefeed & ¬
		"          rm -f \"$tmp\"" & linefeed & ¬
		"          echo 'DOS Tribute migration failed: link' >&2" & linefeed & ¬
		"          exit 1" & linefeed & ¬
		"        fi" & linefeed & ¬
		"      else" & linefeed & ¬
		"        rm -f \"$tmp\"" & linefeed & ¬
		"        echo 'DOS Tribute migration failed: copy' >&2" & linefeed & ¬
		"        exit 1" & linefeed & ¬
		"      fi" & linefeed & ¬
		"      rm -f \"$tmp\"" & linefeed & ¬
		"    fi" & linefeed & ¬
		"  fi" & linefeed & ¬
		"done"
	
	set migrationResult to do shell script migrationScript
	if migrationResult contains "CONFLICT:" then
		if mylanguage is "English" then
			set warningText to "Old and new DOS Tribute data files both exist. The new files have been kept unchanged; old files have not been deleted or merged." & return & return & "Please review the files in:" & return & dataDir
		else
			set warningText to "DOS Tributeの旧ファイルと新ファイルが両方存在します。新しいファイルは上書きせず、旧ファイルも削除・統合していません。" & return & return & "以下のフォルダで内容をご確認ください。" & return & dataDir
		end if
		display dialog warningText buttons {"OK"} default button "OK" with icon caution
	end if
end migrateDOSTributeFiles

on gameDataDir()
	set baseDir to POSIX path of (path to application support folder from user domain) & "Rogue/"
	
	if mygameversion is "5.4" then
		return baseDir & "5.4/"
	else if mygameversion is "Hybrid" then
		return baseDir & "Hybrid/"
	else if mygameversion is "Clone III" then
		return baseDir & "Clone III/"
	else if mygameversion is "DOS Tribute" then
		return baseDir & "DOS 1.48/"
	else if mygameversion is "3.6" then
		return baseDir & "3.6/"
	else if mygameversion is "3.4" then
		return baseDir & "3.4/"
	else if mygameversion is "5.3" then
		return baseDir & "5.3/"
	else if mygameversion is "5.2" then
		return baseDir & "5.2/"
	else if mygameversion is "Clone II" then
		return baseDir & "Clone II/"
	else if mygameversion is "クローン２" then
		return baseDir & "クローン２/"
	else
		return baseDir & "5.4/"
	end if
end gameDataDir

-- 5.4.5旧データを残したまま、新5.4専用の領域を作成する。
-- GUI/CUI共通の排他ディレクトリとマーカーで二重移行を防止する。
on ensure54DataMigration()
	if mygameversion is not "5.4" then return
	set baseDir to POSIX path of (path to application support folder from user domain) & "Rogue"
	set migrateScript to "set -eu" & linefeed & ¬
		"base=" & quoted form of baseDir & linefeed & ¬
		"mkdir -p \"$base\"" & linefeed & ¬
		"lock=\"$base/.rogue54-jec-migration.lock\"" & linefeed & ¬
		"mkdir \"$lock\" || { echo 'migration is locked' >&2; exit 1; }" & linefeed & ¬
		"trap 'rmdir \"$lock\"' 0" & linefeed & ¬
		"old=\"$base/5.4\"; legacy=\"$base/5.4.5\"" & linefeed & ¬
		"if [ -L \"$old\" ] || [ -L \"$legacy\" ]; then echo 'symbolic-link data directory' >&2; exit 1; fi" & linefeed & ¬
		"if [ -e \"$old/.rogue54-jec-v001\" ]; then exit 0; fi" & linefeed & ¬
		"if [ -e \"$old\" ]; then" & linefeed & ¬
		"  [ -d \"$old\" ] || exit 1" & linefeed & ¬
		"  if [ -e \"$legacy\" ]; then echo '5.4 and 5.4.5 both exist, no overwrite' >&2; exit 1; fi" & linefeed & ¬
		"  mv \"$old\" \"$legacy\"" & linefeed & ¬
		"fi" & linefeed & ¬
		"mkdir -p \"$old\"" & linefeed & ¬
		": > \"$old/.rogue54-jec-v001\""
	try
		do shell script migrateScript
	on error errMsg
		if mylanguage is "English" then
			set alertText to "Rogue 5.4 JEC cannot prepare its data directory safely. Existing files were not overwritten." & return & return & errMsg & return & return & baseDir
		else
			set alertText to "Rogue 5.4 JECの保存先を安全に準備できません。既存データの上書きは行っていません。" & return & return & errMsg & return & return & baseDir
		end if
		display dialog alertText buttons {"OK"} default button "OK" with icon caution
		error number -128
	end try
end ensure54DataMigration

-- CUI版と共通のSavedVersionXX_rogueopt_file[_value]を新規作成と再開検索に使う。
-- 外部file=はGUIの検索先と不一致になり得るため、従来どおり無視する。
on configuredSaveFileValue()
	set prefKey to (my versionSettingsPrefix(mygameversion)) & "_rogueopt_file"
	if (my cuiSavedAdditionalOptionMode("file")) is "custom" then
		set selectedFile to my readDefaults(prefKey & "_value", "")
		if my allOptionsValidText(selectedFile, "file") then return selectedFile
	end if
	return saveFileName
end configuredSaveFileValue

on configuredSavePath()
	set fileValue to my configuredSaveFileValue()
	if fileValue starts with "~/" then
		return (POSIX path of (path to home folder)) & (text 3 thru -1 of fileValue)
	else if fileValue starts with "/" then
		return fileValue
	end if
	return (my gameDataDir()) & fileValue
end configuredSavePath

on chooseResumeSavePath()
	my ensure54DataMigration()
	set standardPath to my configuredSavePath()
	set saveDir to my gameDataDir()
	do shell script "mkdir -p " & quoted form of saveDir
	set standardExists to false
	try
		do shell script "test -f " & quoted form of standardPath
		set standardExists to true
	end try
	if standardExists then
		try
			if mylanguage is "English" then
				set replyChoice to display dialog "Saved game found:" & return & standardPath & return & return & "Which file would you like to resume?" buttons {"Cancel", "Choose Another…", "Resume Default"} default button "Resume Default" cancel button "Cancel"
				set choiceText to button returned of replyChoice
				if choiceText is "Resume Default" then return standardPath
			else
				set replyChoice to display dialog "セーブファイルが見つかりました。" & return & standardPath & return & return & "どのファイルから再開しますか？" buttons {"キャンセル", "別のファイルを選択…", "このファイルから再開"} default button "このファイルから再開" cancel button "キャンセル"
				set choiceText to button returned of replyChoice
				if choiceText is "このファイルから再開" then return standardPath
			end if
		on error number -128
			return ""
		end try
	end if
	try
		set baseLocation to (POSIX file saveDir) as alias
		set chosenFile to choose file with prompt (my labelText("再開するセーブファイルを選択してください", "Choose a saved game file to resume")) default location baseLocation
		return POSIX path of chosenFile
	on error number -128
		return ""
	end try
	return ""
end chooseResumeSavePath

on gameDataDirCommand()
	my ensure54DataMigration()
	return "mkdir -p " & quoted form of (my gameDataDir()) & " ; cd " & quoted form of (my gameDataDir()) & " ; "
end gameDataDirCommand


on quitLauncher()
	try
		if mainWindow is not missing value then
			mainWindow's setDelegate:(missing value)
			mainWindow's |close|()
			set mainWindow to missing value
		end if
	end try
	
	try
		current application's NSApp's terminate:(missing value)
	on error
		my quitLauncher()
	end try
end quitLauncher

-- ============================================================
-- スコア表示・墓標表示
-- ============================================================
on showScores()
	my applyGameVersionSettings()
	if mylanguage is "English" then
		set returnPrompt to "== Press return =="
		set backPrompt to "Return to Rogue? ( y or n )"
	else
		set returnPrompt to "＝リターンを押してください＝"
		set backPrompt to "アプリに戻りますか？ ( y または n )"
	end if
	
	runTerminalScript("sleep 0.3; " & my rogueOptsEnv("") & my gameDataDirCommand() & "clear ; " & roguepath & "/" & execName & " -s ; read -p \"" & returnPrompt & "\" ; while true; do clear ; echo \"" & backPrompt & "\" ; read -sn 1 input ; if [ \"$input\" = \"y\" ]; then open " & appBundlePath & ";" & my restartMessage() & quitTerminal & " ; elif [ \"$input\" = \"n\" ]; then " & my goodbyeMessage() & quitTerminal & " ; fi ; done")
	my quitLauncher()
	error number -128
end showScores

on showTombstone()
	my applyGameVersionSettings()
	if mygameversion is not "5.4" and mygameversion is not "Hybrid" and mygameversion is not "5.3" then
		run me
		error number -128
	end if
	
	set myarg to "-d"
	setoption()
	
	-- 5.4's -d demonstration already provides its own replay prompt.
	-- Once it ends, offer only the usual return-to-app choice for this GUI button.
	if mygameversion is "5.4" then
		if mylanguage is "English" then
			set backPrompt to "Return to Rogue? ( y or n )"
		else
			set backPrompt to "アプリに戻りますか？ ( y または n )"
		end if
		runTerminalScript("sleep 0.3; " & rogueopts & my gameDataDirCommand() & "clear ; " & roguepath & "/" & execName & " " & myarg & " ; while true; do clear ; echo \"" & backPrompt & "\" ; read -sn 1 input ; if [ \"$input\" = \"y\" ]; then open " & appBundlePath & ";" & my restartMessage() & quitTerminal & " ; elif [ \"$input\" = \"n\" ]; then " & my goodbyeMessage() & quitTerminal & " ; fi ; done")
		my quitLauncher()
		error number -128
	end if
	
	if mylanguage is "English" then
		set againPrompt to "Show tombstone again? ( y or n )"
		set backPrompt to "Return to Rogue? ( y or n )"
	else
		set againPrompt to "もう一度墓標を表示しますか？ ( y または n )"
		set backPrompt to "アプリに戻りますか？ ( y または n )"
	end if
	
	runTerminalScript("sleep 0.3; " & rogueopts & my gameDataDirCommand() & "clear ; " & roguepath & "/" & execName & " " & myarg & " ; while true; do clear ; echo \"" & againPrompt & "\" ; read -sn 1 input ; if [ \"$input\" = \"y\" ]; then clear; " & rogueopts & roguepath & "/" & execName & " " & myarg & " ; elif [ \"$input\" = \"n\" ]; then while true; do clear ; echo \"" & backPrompt & "\" ; read -sn 1 input ; if [ \"$input\" = \"y\" ]; then open " & appBundlePath & ";" & my restartMessage() & quitTerminal & " ; elif [ \"$input\" = \"n\" ]; then " & my goodbyeMessage() & quitTerminal & " ; fi ; done ; fi ; done")
	my quitLauncher()
	error number -128
end showTombstone

-- ============================================================
-- ゲームの設定、ターミナルの操作、変数保存のための関数
-- ============================================================
on setoption()
	-- 外部設定はボタン操作時に更新済み。GUIの値から起動オプションを構築する。
	set rogueopts to my buildRogueOpts()
end setoption

on shellQuote(v)
	return quoted form of (v as string)
end shellQuote

-- ============================================================
-- 外部ROGUEOPTSの取得・反映
-- ユーザーのログインシェルの初期化設定を唯一の外部情報源とする。
-- 継承された古いROGUEOPTSやlaunchctlの保存値では補完しない。
-- アプリ起動時: GUI対応項目を初期値として反映。
-- ゲーム起動直前: GUIを再設定せず、GUI未対応項目のみ更新。
-- ============================================================
on readExternalRogueOpts()
	set externalRogueOptsSource to ""
	set shellPath to ""
	-- dsclでアカウントに登録されたログインシェルを取得する。
	try
		set shellPath to do shell script "/usr/bin/dscl . -read \"/Users/$(/usr/bin/id -un)\" UserShell 2>/dev/null | /usr/bin/awk '$1 == \"UserShell:\" { print $2; exit }'"
		if shellPath is "" or shellPath does not start with "/" then return ""
		do shell script "/bin/test -x " & my shellQuote(shellPath)
	on error
		-- シェルが不明・起動不能な場合、古い値には戻らず未対応オプションを空にする。
		return ""
	end try
	
	-- ユーザーのシェル初期化処理から得られた値だけを読む。
	-- env -uで継承したROGUEOPTSを除外し、-licで対話型ログインシェルを起動する。
	-- シェルの起動メッセージが標準出力に混入しても、目印の間のみを取り出す。
	set beginMarker to "__ROGUEOPTS_JEC_BEGIN_83619__"
	set endMarker to "__ROGUEOPTS_JEC_END_83619__"
	set extractCode to "print \"\\n" & beginMarker & "\"; print defined($ENV{ROGUEOPTS}) ? $ENV{ROGUEOPTS} : \"\"; print \"" & endMarker & "\\n\";"
	set shellCommand to "/usr/bin/perl -e " & my shellQuote(extractCode)
	-- Perlのalarmで入力待ちを含むシェル初期化処理を最大5秒で打ち切る。
	set timeoutCode to "alarm 5; exec @ARGV;"
	set commandLine to "/usr/bin/perl -e " & my shellQuote(timeoutCode) & " /usr/bin/env -u ROGUEOPTS " & my shellQuote(shellPath) & " -lic " & my shellQuote(shellCommand) & " 2>/dev/null"
	try
		set shellOutput to do shell script commandLine without altering line endings
		set beginAt to offset of beginMarker in shellOutput
		if beginAt > 0 then
			set remainingText to text (beginAt + (length of beginMarker)) thru -1 of shellOutput
			set endAt to offset of endMarker in remainingText
			if endAt > 0 then
				set externalRogueOptsSource to shellPath
				if endAt is 1 then return ""
				return text 1 thru (endAt - 1) of remainingText
			end if
		end if
	on error
		-- エラーやタイムアウトでは外部追加オプションを破棄し、GUI設定で続行する。
		return ""
	end try
	return ""
end readExternalRogueOpts

on markCurrentVersionEdited()
	if mygameversion is not in externallyEditedVersions then
		set end of externallyEditedVersions to mygameversion
	end if
end markCurrentVersionEdited

on splitExternalRogueOpts()
	if externalRogueOpts is "" then return {}
	set textValue to externalRogueOpts as text
	set oldDelimiters to AppleScript's text item delimiters
	try
		set AppleScript's text item delimiters to ","
		set itemsList to text items of textValue
		set AppleScript's text item delimiters to oldDelimiters
	on error
		set AppleScript's text item delimiters to oldDelimiters
		return {}
	end try
	set resultList to {}
	repeat with eachPart in itemsList
		set cleaned to my trimExternalOption(eachPart as string)
		if cleaned is not "" then set end of resultList to cleaned
	end repeat
	return resultList
end splitExternalRogueOpts

on trimExternalOption(valueText)
	set nsValue to current application's NSString's stringWithString:(valueText as string)
	set trimmedValue to nsValue's stringByTrimmingCharactersInSet:(current application's NSCharacterSet's whitespaceAndNewlineCharacterSet())
	return trimmedValue as text
end trimExternalOption

on externalRawOptionName(optionText)
	set equalAt to offset of "=" in optionText
	if equalAt > 1 then
		return text 1 thru (equalAt - 1) of optionText
	else if equalAt is 1 then
		return ""
	else
		return optionText
	end if
end externalRawOptionName

on externalOptionValue(optionText)
	set equalAt to offset of "=" in optionText
	if equalAt > 0 and equalAt < (length of optionText) then
		return text (equalAt + 1) thru -1 of optionText
	else
		return ""
	end if
end externalOptionValue

-- 略記（col, nocol, pass等）もRogueの既存構文に合わせて判定する。
-- 曖昧な略記や未知のオプションは変更せず、追加オプションとして保持する。
on externalOptionKey(optionText)
	set rawName to my externalRawOptionName(optionText)
	set rawName to ((current application's NSString's stringWithString:rawName)'s lowercaseString()) as text
	set allNames to {"color", "cursor", "idscrl", "terse", "passgo", "jump", "askme", "extchars", "monster", "macro", "doskeys", "name", "fruit", "language", "file", "flush", "step", "seefloor", "tombstone", "score", "inven", "menu"}
	set candidateName to rawName
	if (length of rawName) > 2 and rawName starts with "no" then
		set candidateName to text 3 thru -1 of rawName
	end if
	if candidateName is in allNames then return candidateName
	set matches to {}
	if (length of candidateName) ≥ 2 then
		repeat with knownName in allNames
			if (knownName as string) starts with candidateName then set end of matches to knownName as string
		end repeat
	end if
	if (count of matches) is 1 then return item 1 of matches
	return rawName
end externalOptionKey

on externalOptionIsOff(optionText)
	set rawName to my externalRawOptionName(optionText)
	return ((length of rawName) > 2 and rawName starts with "no")
end externalOptionIsOff

on applyExternalSharedRogueOpts()
	if externalRogueOpts is "" then return
	repeat with eachItem in my splitExternalRogueOpts()
		set optionText to eachItem as text
		set optName to my externalOptionKey(optionText)
		set optValue to my externalOptionValue(optionText)
		if optValue is not "" then
			if optName is "name" then
				set myname to optValue
			else if optName is "fruit" then
				set myfruit to optValue
			end if
		end if
	end repeat
end applyExternalSharedRogueOpts

on applyExternalOptionsForVersion()
	if externalRogueOpts is "" then return
	set settingsChanged to false
	repeat with eachItem in my splitExternalRogueOpts()
		set optText to eachItem as text
		set optName to my externalOptionKey(optText)
		set optValue to my externalOptionValue(optText)
		set boolEnabled to not (my externalOptionIsOff(optText))
		set nextValue to ""
		set propertyName to ""
		
		if optName is "language" then
			if mygameversion is not "クローン２" then
				if optValue is "ja" then
					set mylanguage to "日本語"
				else if optValue is "en" then
					set mylanguage to "English"
				end if
			end if
		else if optName is "color" and my versionHasColor() then
			set propertyName to "color"
			if boolEnabled then
				set nextValue to "カラー"
			else
				set nextValue to "モノクロ"
			end if
		else if optName is "terse" and my versionHasTerse() then
			set propertyName to "terse"
			if boolEnabled then
				set nextValue to "短くする"
			else
				set nextValue to "ふつう"
			end if
		else if optName is "passgo" and my versionHasPassgo() then
			set propertyName to "passgo"
			if boolEnabled then
				set nextValue to "止まらない"
			else
				set nextValue to "止まる"
			end if
		else if optName is "jump" and my versionHasJump() then
			set propertyName to "jump"
			if boolEnabled then
				set nextValue to "True"
			else
				set nextValue to "False"
			end if
		else if optName is "askme" and my versionHasAskme() then
			set propertyName to "askme"
			if boolEnabled then
				set nextValue to "True"
			else
				set nextValue to "False"
			end if
		else if optName is "extchars" and my versionHasMapChars() then
			set propertyName to "mapchars"
			if boolEnabled then
				set nextValue to "拡張"
			else
				set nextValue to "基本"
			end if
		else if optName is "doskeys" and my versionHasCommands() then
			set propertyName to "commands"
			if boolEnabled then
				set nextValue to "DOS 1.48風"
			else
				set nextValue to "5.4風"
			end if
		else if optName is "macro" and my versionHasMacro() and optValue is not "" then
			set propertyName to "macro"
			set nextValue to optValue
		else if optName is "monster" and my versionHasMonster() then
			set propertyName to "monster"
			if optValue is "54" then
				set nextValue to "5.4"
			else if optValue is "52" then
				set nextValue to "5.2"
			else if optValue is "148" then
				set nextValue to "DOS 1.48"
			end if
		end if
		
		if nextValue is not "" then
			if propertyName is "color" and mycolor is not nextValue then
				set mycolor to nextValue
				set settingsChanged to true
			else if propertyName is "terse" and myterse is not nextValue then
				set myterse to nextValue
				set settingsChanged to true
			else if propertyName is "passgo" and mypassgo is not nextValue then
				set mypassgo to nextValue
				set settingsChanged to true
			else if propertyName is "jump" and myjump is not nextValue then
				set myjump to nextValue
				set settingsChanged to true
			else if propertyName is "askme" and myaskme is not nextValue then
				set myaskme to nextValue
				set settingsChanged to true
			else if propertyName is "mapchars" and mymapchars is not nextValue then
				set mymapchars to nextValue
				set settingsChanged to true
			else if propertyName is "commands" and mycommands is not nextValue then
				set mycommands to nextValue
				set settingsChanged to true
			else if propertyName is "macro" and mymacro is not nextValue then
				set mymacro to nextValue
				set settingsChanged to true
			else if propertyName is "monster" and mymonster is not nextValue then
				set mymonster to nextValue
				set settingsChanged to true
			end if
		end if
	end repeat
	-- モダン等のプリセットから外れた場合は表示も「細かく設定」へ合わせる。
	if settingsChanged then set gamemode to "細かく設定"
end applyExternalOptionsForVersion

-- ============================================================
-- CUI版 rogue-mac の「すべてのオプション」と設定を共有する。
-- キー: SavedVersionXX_rogueopt_<項目>
-- 基本GUI項目は従来の SavedVersionXX_my... を利用し、ここでは重複管理しない。
-- inherit（未保存）: ログインシェル側の値、またはゲーム本体の既定値。
-- on/off 等を明示保存: 外部設定よりもCUI版の選択を優先する。
-- file= はGUIの新規ゲーム・再開検索に対応。外部由来のfile=は検索先保護のため除外。
-- ============================================================
-- ============================================================
-- 8バージョン共通の「詳細設定」画面。
-- CUI版にない3バージョンは添付された各原典ソースのオプション定義に従う。
-- 画面には「自動」を置かない。未保存の inherit はCUI版と同じく
-- 外部ROGUEOPTS／ゲーム本体の既定値から具体的な実効値を表示する。
-- 「追加設定をリセット」はOKまで確定せず、キャンセルでは変更しない。
-- ============================================================
on allOptionsButtonClicked:sender
	if allOptionsSheet is not missing value then return
	if mygameversion is not in {"5.4", "Clone III", "DOS Tribute", "3.6", "5.2", "3.4", "5.3", "Clone II", "クローン２", "Hybrid"} then return
	-- 基本GUI設定はすでに変更時に保存されている。外部側だけ最新に更新する。
	set externalRogueOpts to my readExternalRogueOpts()
	my showAllOptionsSheet()
end allOptionsButtonClicked:

-- CUI対応5バージョンは advanced_option_keys() と同順。
-- Hybrid / Clone II / クローン２は各ソースに基づく追加項目。
-- fileはCUI版の標準／個別指定と同じ二択で、保存先検索も共通化。
on allOptionsKeysForVersion()
	if mygameversion is "5.4" then
		return {"color", "cursor", "seefloor", "terse", "flush", "jump", "passgo", "tombstone", "inven", "name", "fruit", "language", "file"}
	else if mygameversion is "Clone III" then
		return {"color", "cursor", "jump", "passgo", "noaskquit", "noskull", "name", "fruit", "language", "file"}
	else if mygameversion is "DOS Tribute" then
		return {"color", "cursor", "extchars", "terse", "jump", "doskeys", "menu", "macro", "name", "fruit", "language", "file"}
	else if mygameversion is "3.6" or mygameversion is "3.4" then
		return {"terse", "flush", "jump", "step", "askme", "name", "fruit", "language", "file"}
	else if mygameversion is "5.3" then
		return {"terse", "flush", "jump", "seefloor", "passgo", "tombstone", "inven", "name", "fruit", "language", "file"}
	else if mygameversion is "5.2" then
		return {"color", "cursor", "terse", "flush", "jump", "step", "askme", "passgo", "name", "fruit", "language", "file"}
	else if mygameversion is "Hybrid" then
		-- Hybrid 086: options.c の実装に従う。monsterは独立したROGUEOPTS指定。
		return {"terse", "jump", "passgo", "macro", "color", "extchars", "cursor", "monster", "name", "fruit", "language", "file"}
	else if mygameversion is "Clone II" then
		-- Clone II JEC: 日本語・英語切替 (language=ja/en) と旧来の追加オプションを併用。
		return {"jump", "noaskquit", "noskull", "name", "fruit", "language", "file"}
	else if mygameversion is "クローン２" then
		-- この版のROGUEOPTSにはaskquitがない。directoryは保存先管理に任せる。
		return {"color", "jump", "passgo", "tombstone", "map", "name", "fruit", "file"}
	end if
	return {}
end allOptionsKeysForVersion

-- CUI版 advanced_shared_target() に合わせ、共有値の二重保存を防ぐ。
on allOptionsSharedTarget(optKey)
	if optKey is "name" or optKey is "fruit" or optKey is "language" then return optKey
	if optKey is "color" and mygameversion is in {"5.4", "Clone III", "DOS Tribute", "5.2", "Hybrid", "クローン２"} then return "color"
	if optKey is "terse" and mygameversion is in {"5.4", "DOS Tribute", "3.6", "5.2", "3.4", "5.3", "Hybrid"} then return "terse"
	if optKey is "passgo" and mygameversion is in {"5.4", "Clone III", "5.2", "5.3", "クローン２"} then return "passgo"
	if optKey is "jump" and mygameversion is in {"5.4", "Clone III", "3.6", "3.4", "5.3", "Clone II", "クローン２"} then return "jump"
	if optKey is "askme" and mygameversion is in {"3.6", "5.2", "3.4"} then return "askme"
	if optKey is "extchars" and mygameversion is in {"DOS Tribute", "Hybrid"} then return "mapchars"
	if optKey is "doskeys" and mygameversion is "DOS Tribute" then return "commands"
	if optKey is "macro" and mygameversion is in {"DOS Tribute", "Hybrid"} then return "macro"
	if optKey is "monster" and mygameversion is "Hybrid" then return "monster"
	return ""
end allOptionsSharedTarget

on allOptionsDisplayedKey(optionKey)
	-- The existing preference key remains tombstone, but 5.4's native ROGUEOPTS key is score.
	if mygameversion is "5.4" and optionKey is "tombstone" then return "score"
	return optionKey
end allOptionsDisplayedKey

on allOptionsLabelForKey(optKey)
	if mylanguage is "English" then
		if optKey is "color" then return "Color"
		if optKey is "cursor" then return "Cursor"
		if optKey is "seefloor" then return "Lit floor"
		if optKey is "terse" then return "Message length"
		if optKey is "flush" then return "Flush typeahead"
		if optKey is "jump" then return "Skip run frames"
		if optKey is "passgo" then return "Follow corners"
		if optKey is "tombstone" then
			if mygameversion is "5.4" then return "Death tombstone and score"
			return "Tombstone"
		end if
		if optKey is "inven" then return "Inventory style"
		if optKey is "noaskquit" or optKey is "askquit" then return "Quit confirmation"
		if optKey is "noskull" then return "Skull on death"
		if optKey is "map" then return "Map colors"
		if optKey is "monster" then return "Monster ruleset"
		if optKey is "extchars" then return "Extended characters"
		if optKey is "doskeys" then return "DOS key bindings"
		if optKey is "menu" then return "Inventory menu"
		if optKey is "macro" then return "Command macro"
		if optKey is "step" then return "Step-by-step inventory"
		if optKey is "askme" then return "Ask about unidentified items"
		if optKey is "name" then return "Player name"
		if optKey is "fruit" then return "Favorite fruit"
		if optKey is "language" then return "Language"
		if optKey is "file" then return "Save file name"
	else
		if optKey is "color" then return "カラー表示"
		if optKey is "cursor" then return "カーソル表示"
		if optKey is "seefloor" then return "照明範囲の床表示"
		if optKey is "terse" then return "表示の長さ"
		if optKey is "flush" then return "戦闘時の先行入力取消"
		if optKey is "jump" then return "移動中の表示省略"
		if optKey is "passgo" then return "通路の角を自動で曲がる"
		if optKey is "tombstone" then
			if mygameversion is "5.4" then return "死亡時の墓標・スコア表示"
			return "死亡時の墓標表示"
		end if
		if optKey is "inven" then return "持ち物の表示方式"
		if optKey is "noaskquit" or optKey is "askquit" then return "終了時の確認"
		if optKey is "noskull" then return "死亡時の骸骨表示"
		if optKey is "map" then return "マップの配色"
		if optKey is "monster" then return "怪物の設定"
		if optKey is "extchars" then return "拡張文字"
		if optKey is "doskeys" then return "DOS版キー操作"
		if optKey is "menu" then return "持ち物メニュー"
		if optKey is "macro" then return "コマンドマクロ"
		if optKey is "step" then return "持ち物を１行ずつ表示"
		if optKey is "askme" then return "未識別品の確認"
		if optKey is "name" then return "プレイヤー名"
		if optKey is "fruit" then return "好きな果物"
		if optKey is "language" then return "表示言語"
		if optKey is "file" then return "セーブファイル名"
	end if
	return optKey
end allOptionsLabelForKey

on allOptionsChoicesForKey(optKey)
	if optKey is "name" or optKey is "fruit" or optKey is "macro" or optKey is "map" then return {}
	if optKey is "file" then return {"inherit", "custom"}
	if optKey is "inven" then return {"Overwrite", "Slow", "Clear"}
	if optKey is "monster" then return {"54", "52", "148"}
	if optKey is "menu" then return {"on", "sel", "off"}
	if optKey is "language" then return {"ja", "en"}
	return {"on", "off"}
end allOptionsChoicesForKey

on allOptionsChoiceTitle(optKey, choiceValue)
	if optKey is "file" then
		if choiceValue is "inherit" then return my labelText("標準のファイル名", "Standard filename")
		return my labelText("個別に指定", "Custom filename")
	end if
	if optKey is "monster" then
		if choiceValue is "54" then return "5.4"
		if choiceValue is "52" then return "5.2"
		return "DOS 1.48"
	end if
	if optKey is "language" then
		if choiceValue is "ja" then return "日本語"
		return "English"
	end if
	if optKey is "inven" then
		if mylanguage is "English" then return choiceValue
		if choiceValue is "Overwrite" then return "上書き"
		if choiceValue is "Slow" then return "低速"
		return "クリア"
	end if
	if optKey is "menu" and choiceValue is "sel" then return my labelText("選択式", "Select")
	if optKey is "color" then
		if choiceValue is "on" then return my labelText("カラー", "Color")
		return my labelText("モノクロ", "Monochrome")
	end if
	if optKey is "terse" then
		if choiceValue is "on" then return my labelText("短くする", "Short")
		return my labelText("ふつう", "Normal")
	end if
	if optKey is "passgo" then
		if choiceValue is "on" then return my labelText("止まらない", "Do not stop")
		return my labelText("止まる", "Stop")
	end if
	if optKey is "extchars" then
		if choiceValue is "on" then return my labelText("拡張", "Extended")
		return my labelText("基本", "Basic")
	end if
	if optKey is "doskeys" then
		if choiceValue is "on" then return my labelText("DOS 1.48風", "DOS 1.48-style")
		return my labelText("5.4風", "Rogue 5.4-style")
	end if
	if choiceValue is "on" then return my labelText("有効", "On")
	return my labelText("無効", "Off")
end allOptionsChoiceTitle

-- CUI版と同様にゲーム既定値へ「（デフォルト）」を付ける。選択肢は増やさない。
on allOptionsDisplayChoice(optKey, choiceValue)
	set displayValue to my allOptionsChoiceTitle(optKey, choiceValue)
	-- ファイル名は選択肢の名称を読みやすく保つため、(default)の追記を省く。
	if optKey is "file" then return displayValue
	if optKey is not "language" and choiceValue is (my allOptionsGameDefault(optKey)) then
		if mylanguage is "English" then
			return displayValue & " (default)"
		else
			return displayValue & "（デフォルト）"
		end if
	end if
	return displayValue
end allOptionsDisplayChoice

on allOptionsSharedMode(optKey)
	if optKey is "name" then return myname
	if optKey is "fruit" then return myfruit
	if optKey is "macro" then return mymacro
	if optKey is "monster" then
		if mymonster is "5.2" then return "52"
		if mymonster is "DOS 1.48" then return "148"
		return "54"
	end if
	if optKey is "language" then
		if mylanguage is "English" then return "en"
		return "ja"
	end if
	if optKey is "color" then
		if mycolor is "カラー" then return "on"
	else if optKey is "terse" then
		if myterse is "短くする" then return "on"
	else if optKey is "passgo" then
		if mypassgo is "止まらない" then return "on"
	else if optKey is "jump" then
		if myjump is "True" then return "on"
	else if optKey is "askme" then
		if myaskme is "True" then return "on"
	else if optKey is "extchars" then
		if mymapchars is "拡張" then return "on"
	else if optKey is "doskeys" then
		if mycommands is "DOS 1.48風" then return "on"
	end if
	return "off"
end allOptionsSharedMode

-- CUI対応版は Homebrewビルド既定値、新規3版は添付ソースの既定値。
on allOptionsGameDefault(optKey)
	if optKey is "file" then return "inherit"
	if optKey is "inven" then return "Overwrite"
	if optKey is "map" then return "cbmyg"
	if optKey is "monster" then return "54"
	if mygameversion is "Hybrid" and optKey is in {"cursor", "jump", "terse"} then return "off"
	if mygameversion is "クローン２" and optKey is "jump" then return "off"
	if mygameversion is "5.4" and optKey is in {"cursor", "flush", "jump", "terse", "passgo"} then return "off"
	if mygameversion is "5.3" and optKey is in {"flush", "jump", "terse", "passgo"} then return "off"
	if mygameversion is "Clone III" and optKey is in {"cursor", "jump"} then return "off"
	if mygameversion is "DOS Tribute" and optKey is in {"cursor", "jump", "terse"} then return "off"
	if mygameversion is in {"3.6", "3.4"} and optKey is in {"flush", "step", "terse", "jump", "askme"} then return "off"
	if mygameversion is "5.2" and optKey is in {"cursor", "flush", "step", "terse", "jump"} then return "off"
	return "on"
end allOptionsGameDefault

on allOptionsExternalMode(optKey)
	-- CUI版のカーソル「未保存」はGUIカラー設定に連動し、外部cursorは参照しない。
	if optKey is "cursor" then return ""
	set chosenMode to ""
	repeat with eachPart in my splitExternalRogueOpts()
		set optText to eachPart as text
		set matchedKey to my cuiKeyForExternalOption(optText)
		if matchedKey is optKey then
			if optKey is "inven" then
				set valueText to my externalOptionValue(optText)
				set normalized to ((current application's NSString's stringWithString:valueText)'s lowercaseString()) as text
				if normalized starts with "o" or valueText starts with "上書き" then
					set chosenMode to "Overwrite"
				else if normalized starts with "s" or valueText starts with "低速" then
					set chosenMode to "Slow"
				else if normalized starts with "c" or valueText starts with "クリア" then
					set chosenMode to "Clear"
				end if
			else if optKey is "menu" then
				set valueText to my externalOptionValue(optText)
				if valueText is in {"on", "sel", "off"} then set chosenMode to valueText
			else if optKey is "map" then
				set valueText to my externalOptionValue(optText)
				if valueText is "" and optText contains ":" then
					set colonPos to offset of ":" in optText
					if colonPos < (length of optText) then set valueText to text (colonPos + 1) thru -1 of optText
				end if
				if my allOptionsValidText(valueText, "map") then set chosenMode to valueText
			else if optKey is "noaskquit" or optKey is "noskull" then
				set chosenMode to "off"
			else
				if my externalOptionIsOff(optText) then
					set chosenMode to "off"
				else
					set chosenMode to "on"
				end if
			end if
		end if
	end repeat
	return chosenMode
end allOptionsExternalMode

on allOptionsEffectiveAdditionalMode(optKey, ignoreSaved)
	-- CUIのfileには外部から取り込む「自動」値はない。未設定なら標準名。
	if optKey is "file" then
		if not ignoreSaved then
			if (my cuiSavedAdditionalOptionMode("file")) is "custom" then return "custom"
		end if
		return "inherit"
	end if
	if not ignoreSaved then
		set storedMode to my cuiSavedAdditionalOptionMode(optKey)
		if storedMode is "custom" and optKey is "map" then
			return my readDefaults((my versionSettingsPrefix(mygameversion)) & "_rogueopt_map_value", "cbmyg")
		end if
		if storedMode is not "inherit" then return storedMode
	end if
	if optKey is "cursor" then
		if mycolor is "カラー" or (mygameversion is "DOS Tribute" and mymapchars is "拡張") then return "off"
		return "on"
	end if
	set externalMode to my allOptionsExternalMode(optKey)
	if externalMode is not "" then return externalMode
	return my allOptionsGameDefault(optKey)
end allOptionsEffectiveAdditionalMode

on allOptionsBuildLabel(parentView, xPos, yPos, w, h, labelTextValue, isBold)
	set labelControl to current application's NSTextField's alloc()'s initWithFrame:(current application's NSMakeRect(xPos, yPos, w, h))
	labelControl's setStringValue:labelTextValue
	if isBold then
		labelControl's setFont:(current application's NSFont's boldSystemFontOfSize:12)
	else
		labelControl's setFont:(current application's NSFont's systemFontOfSize:12)
	end if
	labelControl's setEditable:false
	labelControl's setSelectable:false
	labelControl's setBordered:false
	labelControl's setDrawsBackground:false
	parentView's addSubview:labelControl
	return labelControl
end allOptionsBuildLabel

on showAllOptionsSheet()
	set allOptionsRows to {}
	set allOptionsFileControl to missing value
	set allOptionsFileEditButton to missing value
	set allOptionsFilePreviousMode to my cuiSavedAdditionalOptionMode("file")
	if allOptionsFilePreviousMode is "custom" then
		set allOptionsPendingFileValue to my readDefaults((my versionSettingsPrefix(mygameversion)) & "_rogueopt_file_value", saveFileName)
	else
		set allOptionsPendingFileValue to saveFileName
	end if
	set allOptionsResetPending to false
	set allOptionsResetBaseline to {}
	set basicKeys to {}
	set extraKeys to {}
	repeat with eachKey in my allOptionsKeysForVersion()
		set optionKey to eachKey as text
		if (my allOptionsSharedTarget(optionKey)) is "" then
			set end of extraKeys to optionKey
		else
			set end of basicKeys to optionKey
		end if
	end repeat
	set windowRect to current application's NSMakeRect(0, 0, 594, 542)
	set allOptionsSheet to current application's NSWindow's alloc()'s initWithContentRect:windowRect styleMask:1 backing:2 defer:false
	allOptionsSheet's setTitle:(my labelText("詳細設定", "Advanced Game Options"))
	allOptionsSheet's setReleasedWhenClosed:false
	set baseView to allOptionsSheet's contentView()
	my allOptionsBuildLabel(baseView, 20, 500, 545, 24, (my windowTitleForVersion()) & "  —  " & my labelText("詳細設定", "Advanced Game Options"), true)
	if mygameversion is in {"Hybrid", "Clone II", "クローン２"} then
		my allOptionsBuildLabel(baseView, 20, 476, 555, 18, my labelText("選択中のゲームに対応する設定です。変更した項目だけを保存します。", "Options supported by this game. Only changed items are saved."), false)
	end if
	set scrollView to current application's NSScrollView's alloc()'s initWithFrame:(current application's NSMakeRect(20, 96, 552, 371))
	scrollView's setHasVerticalScroller:true
	scrollView's setBorderType:(current application's NSBezelBorder)
	set totalRows to (count of basicKeys) + (count of extraKeys)
	set documentHeight to 44 + (totalRows * 35) + 44 + 36
	if documentHeight < 365 then set documentHeight to 365
	set documentView to current application's NSView's alloc()'s initWithFrame:(current application's NSMakeRect(0, 0, 533, documentHeight))
	set currentY to documentHeight - 30
	my allOptionsBuildLabel(documentView, 14, currentY, 500, 20, my labelText("基本設定（メイン画面と共通）", "Regular settings (shared with main window)"), true)
	set currentY to currentY - 36
	repeat with eachKey in basicKeys
		set optionKey to eachKey as text
		my addAllOptionsRow(documentView, optionKey, currentY, true)
		set currentY to currentY - 35
	end repeat
	set currentY to currentY - 10
	set extraHeading to my labelText("追加設定", "Additional settings")
	my allOptionsBuildLabel(documentView, 14, currentY, 500, 20, extraHeading, true)
	set currentY to currentY - 36
	repeat with eachKey in extraKeys
		set optionKey to eachKey as text
		my addAllOptionsRow(documentView, optionKey, currentY, false)
		set currentY to currentY - 35
	end repeat
	scrollView's setDocumentView:documentView
	baseView's addSubview:scrollView
	-- NSViewは非flippedなので、シートを開いたときは最上段から表示する。
	set optionsClip to scrollView's contentView()
	set firstScrollY to documentHeight - 371
	if firstScrollY < 0 then set firstScrollY to 0
	optionsClip's scrollToPoint:(current application's NSMakePoint(0, firstScrollY))
	scrollView's reflectScrolledClipView:optionsClip
	-- 初期表示は空欄にし、リセットを押したときだけ確認文を表示する。
	set allOptionsResetNotice to my allOptionsBuildLabel(baseView, 20, 70, 550, 18, "", false)
	set resetButton to current application's NSButton's alloc()'s initWithFrame:(current application's NSMakeRect(20, 22, 175, 32))
	resetButton's setTitle:(my labelText("追加設定をリセット", "Reset additional options"))
	resetButton's setFont:(current application's NSFont's systemFontOfSize:12)
	resetButton's setBezelStyle:(current application's NSBezelStyleRounded)
	resetButton's setTarget:me
	resetButton's setAction:"allOptionsResetClicked:"
	baseView's addSubview:resetButton
	set cancelButton to current application's NSButton's alloc()'s initWithFrame:(current application's NSMakeRect(370, 22, 93, 32))
	cancelButton's setTitle:(my labelText("キャンセル", "Cancel"))
	cancelButton's setBezelStyle:(current application's NSBezelStyleRounded)
	cancelButton's setTarget:me
	cancelButton's setAction:"allOptionsCancelClicked:"
	baseView's addSubview:cancelButton
	set okButton to current application's NSButton's alloc()'s initWithFrame:(current application's NSMakeRect(471, 22, 101, 32))
	okButton's setTitle:"OK"
	okButton's setBezelStyle:(current application's NSBezelStyleRounded)
	okButton's setKeyEquivalent:return
	okButton's setTarget:me
	okButton's setAction:"allOptionsOKClicked:"
	baseView's addSubview:okButton
	mainWindow's beginSheet:allOptionsSheet completionHandler:(missing value)
end showAllOptionsSheet

on addAllOptionsRow(parentView, optionKey, yPos, isShared)
	-- file行だけは右側に「変更…」ボタンがあるため、ラベル幅を調整して
	-- 選択メニューを十分に広く確保する（標準のファイル名を省略しない）。
	set labelWidth to 288
	if optionKey is "file" then set labelWidth to 220
	my allOptionsBuildLabel(parentView, 18, yPos, labelWidth, 22, (my allOptionsLabelForKey(optionKey)) & "  (" & (my allOptionsDisplayedKey(optionKey)) & ")", false)
	if isShared then
		set initialValue to my allOptionsSharedMode(optionKey)
	else
		set initialValue to my allOptionsEffectiveAdditionalMode(optionKey, false)
	end if
	set valueChoices to my allOptionsChoicesForKey(optionKey)
	if (count of valueChoices) is 0 then
		set controlObject to current application's NSTextField's alloc()'s initWithFrame:(current application's NSMakeRect(325, yPos - 4, 190, 27))
		controlObject's setStringValue:initialValue
		controlObject's setFont:(current application's NSFont's systemFontOfSize:12)
	else
		set controlX to 325
		set controlWidth to 190
		if optionKey is "file" then
			-- file行のみ左へ移動し、右側の「変更…」ボタンとの間を空ける。
			set controlX to 244
			set controlWidth to 206
		end if
		set controlObject to current application's NSPopUpButton's alloc()'s initWithFrame:(current application's NSMakeRect(controlX, yPos - 4, controlWidth, 27)) pullsDown:false
		set displayValues to {}
		repeat with eachChoice in valueChoices
			set end of displayValues to my allOptionsDisplayChoice(optionKey, eachChoice as text)
		end repeat
		controlObject's addItemsWithTitles:displayValues
		set selectedPosition to my allOptionsModePosition(valueChoices, initialValue)
		controlObject's selectItemAtIndex:(selectedPosition - 1)
	end if
	parentView's addSubview:controlObject
	if optionKey is "file" then
		set allOptionsFileControl to controlObject
		controlObject's setTarget:me
		controlObject's setAction:"allOptionsFileModeChanged:"
		controlObject's setToolTip:(my configuredSavePath())
		set allOptionsFileEditButton to current application's NSButton's alloc()'s initWithFrame:(current application's NSMakeRect(454, yPos - 4, 66, 27))
		allOptionsFileEditButton's setTitle:(my labelText("変更…", "Edit…"))
		allOptionsFileEditButton's setFont:(current application's NSFont's systemFontOfSize:11)
		allOptionsFileEditButton's setBezelStyle:(current application's NSBezelStyleRounded)
		allOptionsFileEditButton's setTarget:me
		allOptionsFileEditButton's setAction:"allOptionsFileEditClicked:"
		allOptionsFileEditButton's setEnabled:(initialValue is "custom")
		parentView's addSubview:allOptionsFileEditButton
	end if
	set end of allOptionsRows to {optionName:optionKey, sharedRow:isShared, controlRef:controlObject, modeChoices:valueChoices, initialMode:initialValue}
end addAllOptionsRow

-- CUI版の「標準のファイル名／個別に指定」に合わせた入力。
-- ファイル名はOKするまではNSUserDefaultsに書かず、キャンセルできるようにする。
on allOptionsFileModeChanged:sender
	if sender is missing value then return
	set fileMode to "inherit"
	if (sender's indexOfSelectedItem() as integer) is 1 then set fileMode to "custom"
	if fileMode is "custom" and allOptionsFilePreviousMode is not "custom" then
		if not (my allOptionsEditFileValue()) then
			sender's selectItemAtIndex:0
			return
		end if
	end if
	set allOptionsFilePreviousMode to fileMode
	my allOptionsUpdateFileToolTip()
	if allOptionsFileEditButton is not missing value then
		allOptionsFileEditButton's setEnabled:(fileMode is "custom")
	end if
end allOptionsFileModeChanged:

on allOptionsFileEditClicked:sender
	if allOptionsFileControl is missing value then return
	if (allOptionsFileControl's indexOfSelectedItem() as integer) is not 1 then return
	if my allOptionsEditFileValue() then my allOptionsUpdateFileToolTip()
end allOptionsFileEditClicked:

on allOptionsUpdateFileToolTip()
	if allOptionsFileControl is missing value then return
	if allOptionsFilePreviousMode is "custom" then
		allOptionsFileControl's setToolTip:allOptionsPendingFileValue
	else
		allOptionsFileControl's setToolTip:saveFileName
	end if
end allOptionsUpdateFileToolTip

on allOptionsEditFileValue()
	repeat
		try
			set saveFolderPath to my gameDataDir()
			set filePromptJa to "セーブファイル名を入力してください（例：mygame.save）。" & return & return & "ファイル名だけを入力すると、次のフォルダに保存されます。" & return & saveFolderPath & return & return & "別の場所に保存したい場合は、保存先を含むフルパスを入力してください。"
			set filePromptEn to "Enter a save filename (for example, mygame.save)." & return & return & "A filename alone saves the game in this folder:" & return & saveFolderPath & return & return & "To save elsewhere, enter the full path, including the filename."
			set fileDialog to display dialog (my labelText(filePromptJa, filePromptEn)) default answer allOptionsPendingFileValue buttons {my labelText("キャンセル", "Cancel"), "OK"} default button "OK" cancel button 1
			set proposedFileValue to text returned of fileDialog
		on error number -128
			return false
		end try
		if my allOptionsValidText(proposedFileValue, "file") then
			set allOptionsPendingFileValue to proposedFileValue
			return true
		end if
		display dialog (my labelText("空欄、カンマ、改行・制御文字、または長すぎるファイル名は指定できません。", "The filename cannot be empty, contain commas or control characters, or exceed the permitted length.")) buttons {"OK"} default button "OK" with icon caution
	end repeat
end allOptionsEditFileValue

on allOptionsModePosition(choicesList, selectedValue)
	repeat with i from 1 to (count of choicesList)
		if (item i of choicesList) is selectedValue then return i
	end repeat
	return 1
end allOptionsModePosition

on allOptionsRowValue(rowInfo)
	set ctl to controlRef of rowInfo
	set choicesList to modeChoices of rowInfo
	if (count of choicesList) is 0 then return ctl's stringValue() as text
	set choiceIndex to (ctl's indexOfSelectedItem() as integer) + 1
	if choiceIndex < 1 or choiceIndex > (count of choicesList) then return initialMode of rowInfo
	return item choiceIndex of choicesList
end allOptionsRowValue

on allOptionsResetClicked:sender
	set allOptionsResetPending to true
	set allOptionsResetBaseline to {}
	repeat with rowInfo in allOptionsRows
		if not (sharedRow of rowInfo) then
			set optKey to optionName of rowInfo
			set fallbackMode to my allOptionsEffectiveAdditionalMode(optKey, true)
			set end of allOptionsResetBaseline to {optionName:optKey, resetMode:fallbackMode}
			set ctl to controlRef of rowInfo
			if (count of (modeChoices of rowInfo)) is 0 then
				(ctl's setStringValue:fallbackMode)
			else
				set positionValue to my allOptionsModePosition(modeChoices of rowInfo, fallbackMode)
				(ctl's selectItemAtIndex:(positionValue - 1))
			end if
		end if
	end repeat
	-- fileもCUI版の追加設定リセット対象。標準名に戻すがOKまでは保存しない。
	set allOptionsFilePreviousMode to "inherit"
	set allOptionsPendingFileValue to saveFileName
	if allOptionsFileEditButton is not missing value then allOptionsFileEditButton's setEnabled:false
	my allOptionsUpdateFileToolTip()
	allOptionsResetNotice's setStringValue:(my labelText("追加設定のリセットは「OK」で確定します。", "Click OK to confirm resetting additional options."))
end allOptionsResetClicked:

on allOptionsBaselineModeForKey(optKey)
	repeat with savedRow in allOptionsResetBaseline
		if (optionName of savedRow) is optKey then return resetMode of savedRow
	end repeat
	return my allOptionsEffectiveAdditionalMode(optKey, true)
end allOptionsBaselineModeForKey

on allOptionsCancelClicked:sender
	my closeAllOptionsSheet()
end allOptionsCancelClicked:

on closeAllOptionsSheet()
	if allOptionsSheet is not missing value then
		mainWindow's endSheet:allOptionsSheet
		allOptionsSheet's orderOut:(missing value)
		set allOptionsSheet to missing value
	end if
	set allOptionsRows to {}
	set allOptionsResetPending to false
	set allOptionsResetBaseline to {}
	set allOptionsResetNotice to missing value
	set allOptionsFileControl to missing value
	set allOptionsFileEditButton to missing value
	set allOptionsFilePreviousMode to "inherit"
	set allOptionsPendingFileValue to ""
end closeAllOptionsSheet

-- UTF-8の文字列を端末で表示するおおよその桁数に換算する。
-- 5.3本体のNAME(32桁)/FRUIT(50桁)の入力上限と照合する。
on utf8DisplayCells(rawValue)
	set widthScript to "use utf8; my $s = shift; my $w = 0; for my $g ($s =~ /\\X/g) { next if $g =~ /^\\p{Mark}+$/; $w += ($g =~ /[\\p{East_Asian_Width=Wide}\\p{East_Asian_Width=Fullwidth}]/) ? 2 : 1; } print $w;"
	set shellCmd to "/usr/bin/perl -CSDA -e " & my shellQuote(widthScript) & " -- " & my shellQuote(rawValue)
	return (do shell script shellCmd) as integer
end utf8DisplayCells

on allOptionsValidText(rawValue, optionName)
	if rawValue is "" or rawValue contains "," or rawValue contains return or rawValue contains linefeed then return false
	if optionName is "map" then
		-- Japanese Clone II recognizes only the eight original palette codes.
		if (length of rawValue) > 5 then return false
		repeat with i from 1 to (length of rawValue)
			if "wrgybmc?WRGYBMC" does not contain (character i of rawValue) then return false
		end repeat
		return true
	end if
	set textObj to current application's NSString's stringWithString:rawValue
	set controlParts to textObj's componentsSeparatedByCharactersInSet:(current application's NSCharacterSet's controlCharacterSet())
	if (controlParts's |count|() as integer) > 1 then return false
	set widthMax to 0
	if optionName is "file" then
		if rawValue ends with "/" then return false
		set pathMax to 1023
		if mygameversion is "5.4" then
			set byteMax to 79
			set pathMax to 79
		else if mygameversion is "Clone III" then
			set byteMax to 80
			set pathMax to 80
		else if mygameversion is "DOS Tribute" or mygameversion is "Hybrid" then
			-- Their ROGUEOPTS string parser copies at most 48 bytes.
			set byteMax to 48
		else if mygameversion is "3.6" then
			set byteMax to 255
			set pathMax to 255
		else if mygameversion is "3.4" then
			set byteMax to 511
			set pathMax to 511
		else if mygameversion is "Clone II" then
			set byteMax to 253
			set pathMax to 253
		else if mygameversion is "クローン２" then
			set byteMax to 4095
			set pathMax to 4095
		else
			set byteMax to 1023
		end if
		if rawValue starts with "~/" then
			set expandedValue to (POSIX path of (path to home folder)) & (text 3 thru -1 of rawValue)
			set expandedObj to current application's NSString's stringWithString:expandedValue
			if ((expandedObj's lengthOfBytesUsingEncoding:(current application's NSUTF8StringEncoding)) as integer) > pathMax then return false
		end if
	else if optionName is "macro" then
		set byteMax to 40
		-- Both DOS Tribute and Hybrid Edition use x to execute a macro.
		if rawValue contains "x" then return false
	else if optionName is "name" or optionName is "fruit" then
		if mygameversion is "5.4" then
			set byteMax to 50
		else if mygameversion is "5.3" then
			set byteMax to 79
			if optionName is "name" then
				set widthMax to 32
			else
				set widthMax to 50
			end if
		else if mygameversion is "Clone III" then
			set byteMax to 80
		else if mygameversion is "DOS Tribute" then
			if optionName is "name" then
				set byteMax to 1023
				set widthMax to 23
			else
				set byteMax to 48
			end if
		else if mygameversion is "Hybrid" then
			set byteMax to 48
		else if mygameversion is "3.6" then
			set byteMax to 255
			set widthMax to 40
		else if mygameversion is "5.2" then
			set byteMax to 79
		else if mygameversion is "3.4" then
			set byteMax to 79
			set widthMax to 50
		else if mygameversion is "Clone II" then
			if optionName is "name" then
				set byteMax to 29
			else
				set byteMax to 30
			end if
		else if mygameversion is "クローン２" then
			set byteMax to 79
			if optionName is "name" then set widthMax to 28
		else
			set byteMax to 79
		end if
	else
		return false
	end if
	set byteCount to (textObj's lengthOfBytesUsingEncoding:(current application's NSUTF8StringEncoding)) as integer
	if byteCount > byteMax then return false
	if widthMax > 0 then
		try
			set cells to my utf8DisplayCells(rawValue)
			if cells > widthMax then return false
		on error
			return false
		end try
	end if
	return true
end allOptionsValidText

on allOptionsSetSharedMode(optionName, newMode)
	if optionName is "name" then
		set myname to newMode
	else if optionName is "fruit" then
		set myfruit to newMode
	else if optionName is "macro" then
		set mymacro to newMode
	else if optionName is "monster" then
		if newMode is "52" then
			set mymonster to "5.2"
		else if newMode is "148" then
			set mymonster to "DOS 1.48"
		else
			set mymonster to "5.4"
		end if
	else if optionName is "language" then
		if newMode is "en" then
			set mylanguage to "English"
		else
			set mylanguage to "日本語"
		end if
	else if optionName is "color" then
		if newMode is "on" then
			set mycolor to "カラー"
		else
			set mycolor to "モノクロ"
		end if
	else if optionName is "terse" then
		if newMode is "on" then
			set myterse to "短くする"
		else
			set myterse to "ふつう"
		end if
	else if optionName is "passgo" then
		if newMode is "on" then
			set mypassgo to "止まらない"
		else
			set mypassgo to "止まる"
		end if
	else if optionName is "jump" then
		if newMode is "on" then
			set myjump to "True"
		else
			set myjump to "False"
		end if
	else if optionName is "askme" then
		if newMode is "on" then
			set myaskme to "True"
		else
			set myaskme to "False"
		end if
	else if optionName is "extchars" then
		if newMode is "on" then
			set mymapchars to "拡張"
		else
			set mymapchars to "基本"
		end if
	else if optionName is "doskeys" then
		if newMode is "on" then
			set mycommands to "DOS 1.48風"
		else
			set mycommands to "5.4風"
		end if
	end if
end allOptionsSetSharedMode

on allOptionsOKClicked:sender
	-- 入力が不正な場合は一切保存せず、設定シートを開いたままにする。
	if allOptionsFileControl is not missing value then
		if (allOptionsFileControl's indexOfSelectedItem() as integer) is 1 then
			if not (my allOptionsValidText(allOptionsPendingFileValue, "file")) then
				display dialog (my labelText("セーブファイル名が正しくありません。", "Invalid save filename.")) buttons {"OK"} default button "OK" with icon caution
				return
			end if
		end if
	end if
	repeat with rowInfo in allOptionsRows
		if (not (sharedRow of rowInfo)) and ((optionName of rowInfo) is "map") then
			set newMapValue to my allOptionsRowValue(rowInfo)
			if not (my allOptionsValidText(newMapValue, "map")) then
				display dialog (my labelText("マップの配色は1～5文字の色記号（w/r/g/y/b/m/c/?）で指定してください。", "Use 1–5 color letters (w/r/g/y/b/m/c/?) for the map palette.")) buttons {"OK"} default button "OK" with icon caution
				return
			end if
		end if
	end repeat
	repeat with rowInfo in allOptionsRows
		if sharedRow of rowInfo then
			set optKey to optionName of rowInfo
			if optKey is in {"name", "fruit", "macro"} then
				set valueText to my allOptionsRowValue(rowInfo)
				if valueText is not (initialMode of rowInfo) and not (my allOptionsValidText(valueText, optKey)) then
					if mylanguage is "English" then
						display dialog "Invalid " & optKey & ": empty values, commas, control characters and excessive UTF-8 length are not allowed." buttons {"OK"} default button "OK" with icon caution
					else
						display dialog (my allOptionsLabelForKey(optKey)) & "に使用できない文字、または長すぎる文字列が含まれています。" buttons {"OK"} default button "OK" with icon caution
					end if
					return
				end if
			end if
		end if
	end repeat
	set didChangeBasics to false
	set didChangeLanguage to false
	repeat with rowInfo in allOptionsRows
		if sharedRow of rowInfo then
			set optKey to optionName of rowInfo
			set choiceValue to my allOptionsRowValue(rowInfo)
			if choiceValue is not (initialMode of rowInfo) then
				my allOptionsSetSharedMode(optKey, choiceValue)
				set didChangeBasics to true
				if optKey is "language" then set didChangeLanguage to true
				if optKey is not in {"language", "name", "fruit"} then set gamemode to "細かく設定"
			end if
		end if
	end repeat
	if didChangeBasics then
		my markCurrentVersionEdited()
		if didChangeLanguage then my syncFruitForLanguage()
		my writeCurrentSettings()
	end if
	set prefs to current application's NSUserDefaults's alloc()'s initWithSuiteName:suiteName
	set keyPrefix to (my versionSettingsPrefix(mygameversion)) & "_rogueopt_"
	repeat with rowInfo in allOptionsRows
		if not (sharedRow of rowInfo) then
			set optKey to optionName of rowInfo
			set chosenMode to my allOptionsRowValue(rowInfo)
			if optKey is "file" then
				-- 未設定はCUIのinherit相当。標準名を選べば以前の個別指定を削除する。
				if allOptionsResetPending or chosenMode is "inherit" then
					(prefs's removeObjectForKey:(keyPrefix & optKey))
					(prefs's removeObjectForKey:(keyPrefix & optKey & "_value"))
				end if
				if chosenMode is "custom" then
					(prefs's setObject:"custom" forKey:(keyPrefix & optKey))
					(prefs's setObject:allOptionsPendingFileValue forKey:(keyPrefix & optKey & "_value"))
				end if
			else if optKey is "map" then
				-- 自動は表示せず、編集済み文字列のみcustomとして保存する。
				if allOptionsResetPending then
					(prefs's removeObjectForKey:(keyPrefix & optKey))
					(prefs's removeObjectForKey:(keyPrefix & optKey & "_value"))
					set resetMode to my allOptionsBaselineModeForKey(optKey)
					if chosenMode is not resetMode then
						(prefs's setObject:"custom" forKey:(keyPrefix & optKey))
						(prefs's setObject:chosenMode forKey:(keyPrefix & optKey & "_value"))
					end if
				else if chosenMode is not (initialMode of rowInfo) then
					(prefs's setObject:"custom" forKey:(keyPrefix & optKey))
					(prefs's setObject:chosenMode forKey:(keyPrefix & optKey & "_value"))
				end if
			else if allOptionsResetPending then
				(prefs's removeObjectForKey:(keyPrefix & optKey))
				set resetMode to my allOptionsBaselineModeForKey(optKey)
				if chosenMode is not resetMode then (prefs's setObject:chosenMode forKey:(keyPrefix & optKey))
			else if chosenMode is not (initialMode of rowInfo) then
				(prefs's setObject:chosenMode forKey:(keyPrefix & optKey))
			end if
		end if
	end repeat
	prefs's synchronize()
	my closeAllOptionsSheet()
	my refreshMainWindowControls()
end allOptionsOKClicked:

on cuiAdditionalOptionNamesForVersion()
	if mygameversion is "5.4" then
		return {"cursor", "seefloor", "flush", "tombstone", "inven", "file"}
	else if mygameversion is "Clone III" then
		return {"cursor", "noaskquit", "noskull", "file"}
	else if mygameversion is "DOS Tribute" then
		return {"cursor", "jump", "menu", "file"}
	else if mygameversion is "3.6" or mygameversion is "3.4" then
		return {"flush", "step", "file"}
	else if mygameversion is "5.3" then
		return {"flush", "seefloor", "tombstone", "inven", "file"}
	else if mygameversion is "5.2" then
		return {"cursor", "flush", "jump", "step", "file"}
	else if mygameversion is "Hybrid" then
		return {"cursor", "jump", "passgo", "file"}
	else if mygameversion is "Clone II" then
		return {"noaskquit", "noskull", "file"}
	else if mygameversion is "クローン２" then
		return {"tombstone", "map", "file"}
	else
		return {}
	end if
end cuiAdditionalOptionNamesForVersion

on cuiSavedAdditionalOptionMode(optionName)
	if optionName is not in (my cuiAdditionalOptionNamesForVersion()) then return "inherit"
	set prefName to (my versionSettingsPrefix(mygameversion)) & "_rogueopt_" & optionName
	set selectedMode to my readDefaults(prefName, "inherit")
	-- 保存値はCUI版の実装に従い、項目ごとに許される形式だけを採用する。
	if optionName is "inven" then
		if selectedMode is "Overwrite" or selectedMode is "Slow" or selectedMode is "Clear" then return selectedMode
	else if optionName is "menu" then
		if selectedMode is "on" or selectedMode is "sel" or selectedMode is "off" then return selectedMode
	else if optionName is "file" then
		if selectedMode is "custom" then
			set fileValue to my readDefaults(prefName & "_value", "")
			if my allOptionsValidText(fileValue, "file") then return "custom"
		end if
	else if optionName is "map" then
		if selectedMode is "custom" then
			set mapValue to my readDefaults(prefName & "_value", "")
			if my allOptionsValidText(mapValue, "map") then return "custom"
		end if
	else
		if selectedMode is "on" or selectedMode is "off" then return selectedMode
	end if
	return "inherit"
end cuiSavedAdditionalOptionMode

-- 5.4/5.3 の ROGUEOPTS inven は表示言語に関係なく英語値を用いる。
-- UIラベルは allOptionsChoiceTitle が日本語化する。
on cuiLocalizedInventoryValue(modeName)
	return modeName
end cuiLocalizedInventoryValue

on normalizeExternalInventoryOption(optionText)
	set originalValue to my externalOptionValue(optionText)
	set loweredValue to ((current application's NSString's stringWithString:originalValue)'s lowercaseString()) as text
	set inventoryMode to ""
	if loweredValue starts with "o" or originalValue starts with "上書き" then
		set inventoryMode to "Overwrite"
	else if loweredValue starts with "s" or originalValue starts with "低速" then
		set inventoryMode to "Slow"
	else if loweredValue starts with "c" or originalValue starts with "クリア" then
		set inventoryMode to "Clear"
	end if
	if inventoryMode is "" then return optionText
	return "inven=" & my cuiLocalizedInventoryValue(inventoryMode)
end normalizeExternalInventoryOption

-- Clone IIIの notomb はCUI版では noskull と同一項目として扱う。
on cuiKeyForExternalOption(optionText)
	set rawName to my externalRawOptionName(optionText)
	set rawName to ((current application's NSString's stringWithString:rawName)'s lowercaseString()) as text
	if mygameversion is "Clone III" or mygameversion is "Clone II" then
		if rawName is "notomb" or rawName is "noskull" then return "noskull"
		if rawName is "noaskquit" then return "noaskquit"
	end if
	if mygameversion is "クローン２" then
		if rawName is "map" or rawName starts with "map:" then return "map"
	end if
	set normalizedName to my externalOptionKey(optionText)
	-- Shared CUI preference key remains tombstone, but new 5.4 accepts score.
	if mygameversion is "5.4" and normalizedName is "score" then return "tombstone"
	if normalizedName is in (my cuiAdditionalOptionNamesForVersion()) then return normalizedName
	return ""
end cuiKeyForExternalOption

on cuiAdditionalOptionToken(optionName, selectedMode)
	if selectedMode is "inherit" then return ""
	if optionName is "file" and selectedMode is "custom" then
		set fileValue to my configuredSaveFileValue()
		-- ~/ を絶対パスにして、ゲーム側とGUI側の保存先解釈を一致させる。
		if fileValue starts with "~/" then set fileValue to (POSIX path of (path to home folder)) & (text 3 thru -1 of fileValue)
		return "file=" & fileValue
	end if
	if optionName is "inven" then return "inven=" & my cuiLocalizedInventoryValue(selectedMode)
	if optionName is "menu" then return "menu=" & selectedMode
	if optionName is "map" and selectedMode is "custom" then
		set mapText to my readDefaults((my versionSettingsPrefix(mygameversion)) & "_rogueopt_map_value", "")
		if my allOptionsValidText(mapText, "map") then return "map=" & mapText
		return ""
	end if
	-- noaskquit/noskull は「無効」を選んだ場合にだけ抑制フラグを送る。
	if optionName is "noaskquit" or optionName is "noskull" then
		if selectedMode is "off" then return optionName
		return ""
	end if
	if mygameversion is "5.4" and optionName is "tombstone" then
		if selectedMode is "on" then return "score"
		if selectedMode is "off" then return "noscore"
	end if
	if selectedMode is "on" then return optionName
	if selectedMode is "off" then return "no" & optionName
	return ""
end cuiAdditionalOptionToken

on cuiExplicitAdditionalOptionsForVersion()
	set optionItems to {}
	repeat with eachOption in my cuiAdditionalOptionNamesForVersion()
		set optName to eachOption as text
		set selectedMode to my cuiSavedAdditionalOptionMode(optName)
		set generatedToken to my cuiAdditionalOptionToken(optName, selectedMode)
		if generatedToken is not "" then set end of optionItems to generatedToken
	end repeat
	return my joinRogueOptsItems(optionItems)
end cuiExplicitAdditionalOptionsForVersion

on joinRogueOptsItems(optionItems)
	set oldDelimiters to AppleScript's text item delimiters
	try
		set AppleScript's text item delimiters to ","
		set joinedOpts to optionItems as text
		set AppleScript's text item delimiters to oldDelimiters
		return joinedOpts
	on error
		set AppleScript's text item delimiters to oldDelimiters
		return ""
	end try
end joinRogueOptsItems

on isLauncherManagedExternalOption(optName)
	-- 外部のfile=はGUIのセーブファイル検索と整合しないため除外する。
	if optName is "file" or optName is "name" or optName is "fruit" or optName is "language" then return true
	if optName is "cursor" and my versionHasColor() then return true
	if optName is "color" and my versionHasColor() then return true
	-- 5.4 no longer accepts idscrl/noidscrl; do not forward old shell tokens.
	if optName is "idscrl" and mygameversion is "5.4" then return true
	if optName is "terse" and my versionHasTerse() then return true
	if optName is "passgo" and my versionHasPassgo() then return true
	if optName is "jump" and my versionHasJump() then return true
	if optName is "askme" and my versionHasAskme() then return true
	if optName is "extchars" and my versionHasMapChars() then return true
	if optName is "monster" and my versionHasMonster() then return true
	if optName is "doskeys" and my versionHasCommands() then return true
	if optName is "macro" and my versionHasMacro() then return true
	return false
end isLauncherManagedExternalOption

on externalExtraOptionsForVersion()
	if externalRogueOpts is "" then return ""
	set retainedItems to {}
	repeat with eachItem in my splitExternalRogueOpts()
		set optText to eachItem as text
		set optName to my externalOptionKey(optText)
		set additionalName to my cuiKeyForExternalOption(optText)
		set isExplicitAdditional to false
		if additionalName is not "" then
			if (my cuiSavedAdditionalOptionMode(additionalName)) is not "inherit" then set isExplicitAdditional to true
		end if
		-- CUIで明示的に保存された追加設定があれば、シェルの古い値は通さない。
		if not isExplicitAdditional and not (my isLauncherManagedExternalOption(optName)) then
			if optText does not contain linefeed and optText does not contain return then
				if mygameversion is in {"5.4", "5.3"} and optName is "inven" then
					set optText to my normalizeExternalInventoryOption(optText)
				else if mygameversion is "5.4" and optName is "tombstone" then
					-- Old shell ROGUEOPTS accepts tombstone; new source uses score.
					if my externalOptionIsOff(optText) then
						set optText to "noscore"
					else
						set optText to "score"
					end if
				end if
				set end of retainedItems to optText
			end if
		end if
	end repeat
	return my joinRogueOptsItems(retainedItems)
end externalExtraOptionsForVersion

-- 全バージョンで言語指定はROGUEOPTSの language=ja/en に統一する。
on rogueOptsEnv(optsValue)
	if mylanguage is "English" then
		set languageOpt to "language=en"
	else
		set languageOpt to "language=ja"
	end if
	
	if optsValue is "" then
		-- セーブ再開とスコア表示は以前と同じく言語のみを渡す。
		set finalOpts to languageOpt
	else
		-- 基本GUI設定 > 外部ROGUEOPTS。CUIで明示保存された追加設定は
		-- 外部の同名項目を置き換える（inheritなら外部をそのまま通す）。
		set finalOpts to optsValue
		set extraOpts to my externalExtraOptionsForVersion()
		if extraOpts is not "" then set finalOpts to finalOpts & "," & extraOpts
		set cuiOpts to my cuiExplicitAdditionalOptionsForVersion()
		if cuiOpts is not "" then set finalOpts to finalOpts & "," & cuiOpts
		set finalOpts to finalOpts & "," & languageOpt
	end if
	
	return "ROGUEOPTS=" & my shellQuote(finalOpts) & " ; export ROGUEOPTS ; "
end rogueOptsEnv

on buildRogueOpts()
	if mycolor is "カラー" then
		set opcolor to "color,nocursor"
	else if my versionHasMapChars() and mymapchars is "拡張" then
		set opcolor to "nocolor,nocursor"
	else
		set opcolor to "nocolor,cursor"
	end if
	-- CUI版でcursorを明示設定した場合のみ、GUIの自動カーソル指定を
	-- 省いてCUI版の値を採用する。色の設定そのものはGUIから取得する。
	if (my cuiSavedAdditionalOptionMode("cursor")) is not "inherit" then
		if mycolor is "カラー" then
			set opcolor to "color"
		else
			set opcolor to "nocolor"
		end if
	end if
	
	if myterse is "短くする" then
		set opterse to "terse"
	else
		set opterse to "noterse"
	end if
	
	if mypassgo is "止まらない" then
		set oppassgo to "passgo"
	else
		set oppassgo to "nopassgo"
	end if
	
	if mymapchars is "拡張" then
		set opmapchars to "extchars"
	else
		set opmapchars to "noextchars"
	end if
	
	if mymonster is "5.2" then
		set opmonster to "monster=52"
	else if mymonster is "DOS 1.48" then
		set opmonster to "monster=148"
	else
		set opmonster to "monster=54"
	end if
	
	-- DOS Tributeでは doskeys がゲーム本体のデフォルトになったため、
	-- 5.4風を選んだ場合だけ nodoskeys を明示する。
	-- DOS Tributeでは何も指定せず、本体のデフォルト doskeys を使用する。
	if mycommands is "5.4風" then
		set opcommands to ",nodoskeys"
	else
		set opcommands to ""
	end if
	if mymacro is "" then
		set mymacro to "v"
	end if
	set opmacro to ",macro=" & mymacro
	
	-- 5.2はjumpを基本GUIで管理しない。CUI版の追加設定が明示されていれば
	-- その値を優先し、なければ外部ROGUEOPTS／ゲーム本体の既定値に従う。
	if mygameversion is "5.2" then
		set opjump to ""
	else if mygameversion is "Clone II" then
		-- Clone IIは jump の肯定形を解釈せず nojump のみを認識する。
		if myjump is "False" then
			set opjump to "nojump,"
		else
			set opjump to ""
		end if
	else if mygameversion is "5.4" then
		if myjump is "True" then
			set opjump to "jump,"
		else
			set opjump to "nojump,"
		end if
	else if mygameversion is "Clone III" or mygameversion is "3.6" or mygameversion is "3.4" or mygameversion is "クローン２" then
		if myjump is "True" then
			set opjump to "jump,"
		else
			set opjump to ""
		end if
	else
		if myjump is "False" then
			set opjump to "nojump,"
		else
			set opjump to ""
		end if
	end if
	
	-- バージョン切替・モード変更後も、現在の設定から必ず生成する。
	-- 3.6 / 5.2以外ではopaskmeをROGUEOPTSへ渡さない。
	if myaskme is "True" then
		set opaskme to "askme,"
	else
		set opaskme to "noaskme,"
	end if
	
	if mygameversion is "Hybrid" then
		return my rogueOptsEnv(opcolor & "," & opmapchars & "," & opmonster & opmacro & "," & opterse & ",fruit=" & myfruit & ",name=" & myname)
	else if mygameversion is "Clone III" then
		return my rogueOptsEnv(opcolor & "," & oppassgo & "," & opjump & "fruit=" & myfruit & ",name=" & myname)
	else if mygameversion is "DOS Tribute" then
		return my rogueOptsEnv(opcolor & "," & opmapchars & opcommands & opmacro & "," & opterse & ",fruit=" & myfruit & ",name=" & myname)
	else if mygameversion is "3.6" or mygameversion is "3.4" then
		return my rogueOptsEnv(opjump & opaskme & opterse & ",fruit=" & myfruit & ",name=" & myname)
	else if mygameversion is "5.3" then
		-- 標準のrogue53.saveを保存先ディレクトリに置く。
		set fileOption to ""
		if (my cuiSavedAdditionalOptionMode("file")) is "inherit" then set fileOption to ",file=rogue53.save"
		return my rogueOptsEnv(opjump & opterse & "," & oppassgo & fileOption & ",fruit=" & myfruit & ",name=" & myname)
	else if mygameversion is "5.2" then
		-- jump/nojumpは基本GUIから指定せず、CUI版の明示設定か外部設定のみ反映。
		return my rogueOptsEnv(opcolor & "," & oppassgo & "," & opaskme & opterse & ",fruit=" & myfruit & ",name=" & myname)
	else if mygameversion is "Clone II" then
		return my rogueOptsEnv(opjump & "fruit=" & myfruit & ",name=" & myname)
	else if mygameversion is "クローン２" then
		return my rogueOptsEnv(opcolor & "," & oppassgo & "," & opjump & "fruit=" & myfruit & ",name=" & myname)
	else
		set wizardSaveOption to ""
		if mygameversion is "5.4" and mywizardmode is "on" then
			if (my cuiSavedAdditionalOptionMode("file")) is "inherit" then set wizardSaveOption to ",file=rogue-wizard.save"
		end if
		return my rogueOptsEnv(opcolor & "," & opjump & opterse & "," & oppassgo & wizardSaveOption & ",fruit=" & myfruit & ",name=" & myname)
	end if
end buildRogueOpts

on startgame(argument, resumeopts)
	my applyGameVersionSettings()
	-- 5.4 handles replay itself (r on the final score screen).
	-- Do not reopen the GUI after a normal game: show the usual goodbye and quit Terminal.
	if mygameversion is "5.4" then
		runTerminalScript(rogueopts & my gameDataDirCommand() & "clear ; " & roguepath & "/" & execName & " " & argument & " ; clear ; " & my goodbyeMessage() & quitTerminal)
		return
	end if
	if mylanguage is "English" then
		set againPrompt to "Play again? ( y or n )"
	else
		set againPrompt to "もう一度遊びますか？ ( y または n )"
	end if
	
	if mygameversion is "3.6" or mygameversion is "5.2" or mygameversion is "3.4" or mygameversion is "5.3" then
		-- Rogueは80×24固定なので、ゲーム終了後のリターン待ちは
		-- curses終了時のカーソル位置に依存せず、24行目先頭へ固定する。
		if mylanguage is "English" then
			set postGamePause to "printf '\\033[24;1H\\033[2K' ; read -p \"== Press return ==\" ; "
		else
			set postGamePause to "printf '\\033[24;1H\\033[2K' ; read -p \"［リターンを押してください］\" ; "
		end if
	else
		set postGamePause to ""
	end if
	
	runTerminalScript(rogueopts & my gameDataDirCommand() & "clear ; " & roguepath & "/" & execName & " " & argument & " ; " & postGamePause & "while true; do clear ; echo \"" & againPrompt & "\" ; read -sn 1 input ; if [ \"$input\" = \"y\" ]; then clear ; " & resumeopts & roguepath & "/" & execName & " ; " & postGamePause & "elif [ \"$input\" = \"n\" ]; then " & my goodbyeMessage() & quitTerminal & " ; fi ; done")
end startgame

on runTerminalScript(myscript)
	set runnerDir to POSIX path of (path to application support folder from user domain) & "Rogue/RunScripts/"
	do shell script "mkdir -p " & quoted form of runnerDir
	
	-- 以前の試行でTerminalが「アプリは起動しているがウインドウはない」状態に残っている場合がある。
	-- その状態では次のウインドウ生成が不安定になるため、Rogue起動前にいったん終了させる。
	try
		if (do shell script "if pgrep -x Terminal >/dev/null 2>&1; then echo 1; else echo 0; fi") is "1" then
			tell application "Terminal"
				if (count of windows) is 0 then
					quit
				end if
			end tell
			delay 0.3
		end if
	end try
	
	-- Rogue起動前にTerminalウインドウがあったかどうかを記録する。
	-- 既存ウインドウがあった場合は、終了時にRogue用ウインドウだけ閉じる。
	set terminalHadWindowsValue to "0"
	try
		if (do shell script "if pgrep -x Terminal >/dev/null 2>&1; then echo 1; else echo 0; fi") is "1" then
			tell application "Terminal"
				if (count of windows) > 0 then
					set terminalHadWindowsValue to "1"
				end if
			end tell
		end if
	end try
	
	set terminalTitle to (my windowTitleForVersion()) & " - RogueSession-" & ((random number from 100000 to 999999) as string)
	
	set runnerPath to do shell script "mktemp " & quoted form of (runnerDir & "run_rogue.sh.XXXXXX")
	set runnerText to "#!/bin/bash" & linefeed & ¬
		"unset HISTFILE" & linefeed & ¬
		"export HISTFILE=/dev/null" & linefeed & ¬
		"export HISTSIZE=0" & linefeed & ¬
		"export SAVEHIST=0" & linefeed & ¬
		"export ROGUE_TERMINAL_TITLE=" & quoted form of terminalTitle & linefeed & ¬
		"export ROGUE_TERMINAL_HAD_WINDOWS=" & terminalHadWindowsValue & linefeed & ¬
		"set +o history 2>/dev/null || true" & linefeed & ¬
		"trap 'rm -f \"$0\"' EXIT" & linefeed & ¬
		myscript & linefeed
	
	do shell script "cat > " & quoted form of runnerPath & " <<'__ROGUE_RUNNER_EOF__'" & linefeed & runnerText & "__ROGUE_RUNNER_EOF__" & linefeed & "chmod 700 " & quoted form of runnerPath
	
	-- Terminalが終了している場合は、do scriptの前にTerminal本体だけを先に起動する。
	-- Terminalの初期化とデフォルトプロファイルの適用が終わってからRogue用ウインドウを作ることで、
	-- 後からフォント設定が上書きされるのを防ぐ。
	if terminalHadWindowsValue is "0" then
		my prepareTerminalForColdLaunch()
	end if
	
	set launchCommand to " unset HISTFILE; export HISTFILE=/dev/null; export HISTSIZE=0; export SAVEHIST=0; sleep 1.0; exec /bin/bash --noprofile --norc " & quoted form of runnerPath
	
	tell application "Terminal"
		do script launchCommand
		set targetWindow to front window
	end tell
	
	my stabilizeTerminalWindow(targetWindow, terminalHadWindowsValue)
	
	tell application "Terminal"
		set custom title of targetWindow to terminalTitle
		try
			set index of targetWindow to 1
		end try
		activate
	end tell
end runTerminalScript

on prepareTerminalForColdLaunch()
	-- launch は activate と異なり、Terminalを前面化せずに本体だけを起動する。
	tell application "Terminal"
		launch
	end tell
	
	-- プロセス起動と初期プロファイル適用の完了を待つ。
	repeat with i from 1 to 30
		try
			if application "Terminal" is running then exit repeat
		end try
		delay 0.1
	end repeat
	delay 1.2
	
	-- Terminalの設定によって起動時に空ウインドウが作られた場合は閉じる。
	-- この時点では起動前に既存ウインドウがなかったことが確認済みなので安全に閉じられる。
	tell application "Terminal"
		try
			repeat while (count of windows) > 0
				close front window
				delay 0.1
			end repeat
		end try
	end tell
	
	delay 0.2
end prepareTerminalForColdLaunch

on stabilizeTerminalWindow(targetWindow, terminalHadWindowsValue)
	my setTerminalWindow(targetWindow)
	
	-- 新規起動時は、ウインドウ作成直後の最終調整に備えて念のため再適用する。
	if terminalHadWindowsValue is "0" then
		delay 0.25
		try
			my setTerminalWindow(targetWindow)
		end try
		
		delay 0.35
		try
			my setTerminalWindow(targetWindow)
		end try
	end if
end stabilizeTerminalWindow

on setTerminal()
	tell application "Terminal"
		my setTerminalWindow(first window)
	end tell
end setTerminal

on setTerminalWindow(targetWindow)
	tell application "Terminal"
		set number of columns of targetWindow to 80
		set number of rows of targetWindow to 24
		set custom title of targetWindow to (my windowTitleForVersion())
		
		-- ターミナルでデフォルト以外のプロファイルを使いたい場合は、下の「--」を削除してプロファイル名を指定する
		-- set current settings of targetWindow to settings set "プロファイル名"
		
		if myfont is "おすすめの設定" then
			set font name of targetWindow to "Andale Mono"
			set font size of targetWindow to "17"
		end if
	end tell
	-- Terminalのプロファイルは作成・変更しない。専用ウインドウのタブのみ一時変更。
	try
		my applyRogueCRTColors(targetWindow)
	on error crtErrorMessage
		log "Rogue CRT color fallback: " & crtErrorMessage
	end try
end setTerminalWindow

on applyRogueCRTColors(targetWindow)
	if mygameversion is not "3.4" and mygameversion is not "3.6" and mygameversion is not "5.3" and mygameversion is not "Clone II" then return
	if myterminaldisplay is "normal" then return
	if myterminaldisplay is "white" then
		set palette to {{53970, 56540, 59624}, {59110, 60909, 62451}, {1799, 2056, 2056}, {18504, 23130, 27242}}
	else if myterminaldisplay is "green" then
		set palette to {{11051, 47288, 20303}, {33924, 62965, 41120}, {1028, 1799, 1028}, {5397, 24415, 13107}}
	else if myterminaldisplay is "amber" then
		set palette to {{58853, 41120, 0}, {65535, 50115, 19018}, {2313, 1799, 514}, {26214, 17733, 6168}}
	else
		return
	end if
	tell application "Terminal"
		set targetTab to selected tab of targetWindow
		set normal text color of targetTab to item 1 of palette
		set bold text color of targetTab to item 2 of palette
		set background color of targetTab to item 3 of palette
		set cursor color of targetTab to item 4 of palette
	end tell
end applyRogueCRTColors

on goodbyeMessage()
	if mylanguage is "English" then
		return "echo \"See you again.\" ;"
	else
		return "echo \"それでは、またね。\" ;"
	end if
end goodbyeMessage

on restartMessage()
	if mylanguage is "English" then
		return "echo \"Returning to the main screen.\" ;"
	else
		return "echo \"初期画面に戻ります。\" ;"
	end if
end restartMessage

-- ============================================================
-- 表示用・内部値変換
-- ============================================================
on localizedModeItems()
	if mygameversion is "Hybrid" then
		if mylanguage is "English" then
			return {"5.4", "5.2", "DOS 1.48", "Custom"}
		else
			return {"5.4", "5.2", "DOS 1.48", "細かく設定"}
		end if
	else if my isClassicOnlyVersion() then
		if mylanguage is "English" then
			return {"Classic", "Custom"}
		else
			return {"クラシック", "細かく設定"}
		end if
	else if mylanguage is "English" then
		return {"Modern", "Classic", "Custom"}
	else
		return {"モダン", "クラシック", "細かく設定"}
	end if
end localizedModeItems

on localizedColorItems()
	if mylanguage is "English" then
		return {"Color", "Monochrome"}
	else
		return {"カラー", "モノクロ"}
	end if
end localizedColorItems

on localizedTerminalDisplayItems()
	if mylanguage is "English" then
		return {"Terminal setting", "White monochrome", "Green monochrome", "Amber monochrome"}
	else
		return {"通常", "白色モノクロ", "緑色モノクロ", "アンバー"}
	end if
end localizedTerminalDisplayItems

on displayTerminalDisplay(v)
	if mylanguage is "English" then
		if v is "white" then return "White monochrome"
		if v is "green" then return "Green monochrome"
		if v is "amber" then return "Amber monochrome"
		return "Terminal setting"
	end if
	if v is "white" then return "白色モノクロ"
	if v is "green" then return "緑色モノクロ"
	if v is "amber" then return "アンバー"
	return "通常"
end displayTerminalDisplay

on internalTerminalDisplay(v)
	if v is "White monochrome" or v is "白色モノクロ" then return "white"
	if v is "Green monochrome" or v is "緑色モノクロ" then return "green"
	if v is "Amber monochrome" or v is "アンバー" then return "amber"
	return "normal"
end internalTerminalDisplay

on localizedTerseItems()
	if mylanguage is "English" then
		return {"Short", "Normal"}
	else
		return {"短くする", "ふつう"}
	end if
end localizedTerseItems

on localizedPassgoItems()
	if mylanguage is "English" then
		return {"Do not stop", "Stop"}
	else
		return {"止まらない", "止まる"}
	end if
end localizedPassgoItems

on localizedMapCharsItems()
	if mylanguage is "English" then
		return {"Extended", "Basic"}
	else
		return {"拡張", "基本"}
	end if
end localizedMapCharsItems

on localizedMonsterItems()
	return {"5.4", "5.2", "DOS 1.48"}
end localizedMonsterItems

on localizedCommandsItems()
	if mylanguage is "English" then
		return {"Rogue 5.4-style", "DOS 1.48-style"}
	else
		return {"5.4風", "DOS 1.48風"}
	end if
end localizedCommandsItems

on localizedJumpItems()
	if mylanguage is "English" then
		return {"On", "Off"}
	else
		return {"有効", "無効"}
	end if
end localizedJumpItems

on localizedFontItems()
	if mylanguage is "English" then
		return {"Rogue display", "Terminal setting"}
	else
		return {"おすすめの設定", "ターミナルの設定"}
	end if
end localizedFontItems

on displayMode(v)
	if v is "5.4" or v is "5.2" or v is "DOS 1.48" then
		return v
	else if mylanguage is "English" then
		if v is "モダン" then
			return "Modern"
		else if v is "クラシック" then
			return "Classic"
		else
			return "Custom"
		end if
	else
		return v
	end if
end displayMode

on internalMode(v)
	if v is "Modern" then
		return "モダン"
	else if v is "Classic" then
		return "クラシック"
	else if v is "Custom" then
		return "細かく設定"
	else
		return v
	end if
end internalMode

on displayColor(v)
	if mylanguage is "English" then
		if v is "カラー" then
			return "Color"
		else
			return "Monochrome"
		end if
	else
		return v
	end if
end displayColor

on internalColor(v)
	if v is "Color" then
		return "カラー"
	else if v is "Monochrome" then
		return "モノクロ"
	else
		return v
	end if
end internalColor

on displayTerse(v)
	if mylanguage is "English" then
		if v is "短くする" then
			return "Short"
		else
			return "Normal"
		end if
	else
		return v
	end if
end displayTerse

on internalTerse(v)
	if v is "Short" then
		return "短くする"
	else if v is "Normal" then
		return "ふつう"
	else
		return v
	end if
end internalTerse

on displayPassgo(v)
	if mylanguage is "English" then
		if v is "止まらない" then
			return "Do not stop"
		else
			return "Stop"
		end if
	else
		return v
	end if
end displayPassgo

on internalPassgo(v)
	if v is "Do not stop" then
		return "止まらない"
	else if v is "Stop" then
		return "止まる"
	else
		return v
	end if
end internalPassgo

on displayMapChars(v)
	if mylanguage is "English" then
		if v is "基本" then
			return "Basic"
		else
			return "Extended"
		end if
	else
		return v
	end if
end displayMapChars

on internalMapChars(v)
	if v is "Basic" then
		return "基本"
	else if v is "Extended" then
		return "拡張"
	else
		return v
	end if
end internalMapChars

on displayMonster(v)
	return v
end displayMonster

on internalMonster(v)
	return v
end internalMonster

on displayCommands(v)
	if mylanguage is "English" then
		if v is "DOS 1.48風" then
			return "DOS 1.48-style"
		else
			return "Rogue 5.4-style"
		end if
	else
		return v
	end if
end displayCommands

on internalCommands(v)
	if v is "DOS 1.48-style" then
		return "DOS 1.48風"
	else if v is "Rogue 5.4-style" then
		return "5.4風"
	else
		return v
	end if
end internalCommands

on displayJump(v)
	if mylanguage is "English" then
		if v is "False" then
			return "Off"
		else
			return "On"
		end if
	else
		if v is "False" then
			return "無効"
		else
			return "有効"
		end if
	end if
end displayJump

on internalJump(v)
	if v is "無効" or v is "Off" then
		return "False"
	else if v is "有効" or v is "On" then
		return "True"
	else if v is "False" then
		return "False"
	else
		return "True"
	end if
end internalJump


on localizedAskmeItems()
	if mylanguage is "English" then
		return {"On", "Off"}
	else
		return {"有効", "無効"}
	end if
end localizedAskmeItems

on displayAskme(v)
	if mylanguage is "English" then
		if v is "False" then
			return "Off"
		else
			return "On"
		end if
	else
		if v is "False" then
			return "無効"
		else
			return "有効"
		end if
	end if
end displayAskme

on internalAskme(v)
	if v is "無効" or v is "Off" then
		return "False"
	else if v is "有効" or v is "On" then
		return "True"
	else if v is "False" then
		return "False"
	else
		return "True"
	end if
end internalAskme
on displayFont(v)
	if mylanguage is "English" then
		if v is "おすすめの設定" then
			return "Rogue display"
		else
			return "Terminal setting"
		end if
	else
		return v
	end if
end displayFont

on internalFont(v)
	if v is "Rogue display" then
		return "おすすめの設定"
	else if v is "Terminal setting" then
		return "ターミナルの設定"
	else
		return v
	end if
end internalFont

on readDefaults(theKey, defaultValue)
	set defaults to current application's NSUserDefaults's alloc()'s initWithSuiteName:suiteName
	set exactValue to defaults's objectForKey:theKey
	if exactValue is missing value then
		return defaultValue
	else
		return exactValue as text
	end if
end readDefaults

on writeDefaults(theKey, theValue)
	set defaults to current application's NSUserDefaults's alloc()'s initWithSuiteName:suiteName
	defaults's setObject:theValue forKey:theKey
	defaults's synchronize()
end writeDefaults
