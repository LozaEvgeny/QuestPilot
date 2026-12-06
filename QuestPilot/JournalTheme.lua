local _,Q=...
local S={gold={.78,.60,.30},ink={.18,.12,.065},ivory={.94,.87,.71}}
Q.JournalTheme=S
function S.Border(f,gold)
    if f.qpBorder then return end
    f.qpBorder={}
    for _,v in ipairs({{"TOPLEFT","TOPRIGHT",nil,1},{"BOTTOMLEFT","BOTTOMRIGHT",nil,1},{"TOPLEFT","BOTTOMLEFT",1,nil},{"TOPRIGHT","BOTTOMRIGHT",1,nil}}) do
        local t=f:CreateTexture(nil,"OVERLAY");t:SetColorTexture(.55,.40,.19,gold and .95 or .65)
        t:SetPoint(v[1],f,v[1],0,0);t:SetPoint(v[2],f,v[2],0,0)
        if v[3] then t:SetWidth(v[3]) else t:SetHeight(v[4]) end
        f.qpBorder[#f.qpBorder+1]=t
    end
end
function S.Paper(f)
    -- Readability must not depend on a legacy texture alias existing in the
    -- localized client. Keep an opaque light base even if the grain is absent.
    if not f.qpPaperBase then
        f.qpPaperBase=f:CreateTexture(nil,"BACKGROUND",nil,-7);f.qpPaperBase:SetAllPoints()
        f.qpPaperBase:SetColorTexture(.91,.84,.69,1)
    end
    if not f.qpPaper then
        f.qpPaper=f:CreateTexture(nil,"BACKGROUND",nil,-6);f.qpPaper:SetAllPoints()
        f.qpPaper:SetTexture("Interface\\QuestFrame\\QuestBG");f.qpPaper:SetTexCoord(0,1,0,.75)
        f.qpPaper:SetAlpha(.10)
    end
    S.Border(f,true)
end
function S.PaperText(value)
    -- Existing quest strings were designed for dark panels. Preserve link
    -- targets and wording, while giving inline status/link colors enough ink.
    return ((value or ""):gsub("|c(%x%x%x%x%x%x%x%x)",function(color)
        local rgb=color:sub(3):lower()
        if rgb=="66ddff" or rgb=="173a56" then return "|cFF173a56" end
        if rgb=="67e8a5" or rgb=="203e20" then return "|cFF203e20" end
        return "|cFF44301b"
    end))
end
function S.Panel(f)
    if not f.qpLeather then
        f.qpLeather=f:CreateTexture(nil,"BACKGROUND",nil,-7);f.qpLeather:SetAllPoints()
        f.qpLeather:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Background")
    end
    S.Border(f)
end
function S.Font(t,size,ink)
    if t.SetFont then
        t:SetFont(_G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",size or 12,"")
        t:SetTextColor(unpack(ink and S.ink or S.ivory))
        if t.SetShadowColor then t:SetShadowColor(0,0,0,ink and 0 or .85);t:SetShadowOffset(0,-1) end
    end
end
function S.Button(b,primary)
    if b.qpStyled then return end;b.qpStyled=true
    if b.SetNormalTexture then
        b:SetNormalTexture("Interface\\Buttons\\UI-Panel-Button-Up")
        b:SetPushedTexture("Interface\\Buttons\\UI-Panel-Button-Down")
        b:SetHighlightTexture("Interface\\Buttons\\UI-Panel-Button-Highlight","ADD")
        local n=b:GetNormalTexture();if n then n:SetTexCoord(0,.625,0,.6875);n:SetVertexColor(primary and 1 or .55,primary and .85 or .62,primary and .65 or .64) end
        local p=b:GetPushedTexture();if p then p:SetTexCoord(0,.625,0,.6875) end
        if b.text then S.Font(b.text,12) end
    end
    S.Border(b,primary)
end
function S.Status(done)
    return done and "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14:0:0|t " or ""
end
