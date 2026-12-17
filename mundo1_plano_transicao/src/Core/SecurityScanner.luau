--!strict
--[[
	GNOSE PRIMORDIAL — MUNDO 1
	Core/SecurityScanner.luau
	Auditor de Segurança Obrigatório (Seção 26).
	Inspeciona toda a hierarquia de qualquer modelo/pasta importada ou construída,
	detectando Scripts, LocalScripts, ModuleScripts, require() dinâmico/externo,
	loadstring, getfenv/setfenv, HttpService, InsertService e ofuscação.
]]

local SecurityScanner = {}

export type SecurityFinding = {
	severity: string, -- "CRITICAL" | "HIGH" | "MEDIUM"
	path: string,
	className: string,
	reason: string,
}

export type ScanReport = {
	targetName: string,
	totalInstances: number,
	scriptCount: number,
	approved: boolean,
	findings: { SecurityFinding },
}

local SUSPICIOUS_PATTERNS = {
	{ pattern = "require%s*%(%s*%d+",             severity = "CRITICAL", label = "require() por AssetId numérico externo" },
	{ pattern = "require%s*%([^\"'].-%)",         severity = "HIGH",     label = "require() dinâmico suspeito" },
	{ pattern = "loadstring",                     severity = "CRITICAL", label = "Uso de loadstring()" },
	{ pattern = "getfenv",                        severity = "CRITICAL", label = "Manipulação de ambiente via getfenv()" },
	{ pattern = "setfenv",                        severity = "CRITICAL", label = "Manipulação de ambiente via setfenv()" },
	{ pattern = "HttpService",                    severity = "HIGH",     label = "Referência a HttpService" },
	{ pattern = "InsertService",                  severity = "CRITICAL", label = "Inserção dinâmica via InsertService" },
	{ pattern = "LoadAsset",                      severity = "CRITICAL", label = "Chamada LoadAsset()" },
	{ pattern = "MarketplaceService",             severity = "MEDIUM",   label = "Referência a MarketplaceService em asset ambiental" },
	{ pattern = "TeleportService",                severity = "HIGH",     label = "Referência a TeleportService não autorizada" },
	{ pattern = "string%.reverse",                severity = "HIGH",     label = "Possível ofuscação (string.reverse)" },
	{ pattern = "string%.char%s*%([%d%s,]+%)",    severity = "HIGH",     label = "Possível ofuscação por bytes (string.char)" },
	{ pattern = "\\x%x%x\\x%x\\x%x",              severity = "HIGH",     label = "Sequência hexadecimal ofuscada" },
	{ pattern = "RunService:IsStudio",            severity = "MEDIUM",   label = "Detecção de Studio (padrão comum de backdoor)" },
}

-- Audita recursivamente uma raiz (Model, Folder ou Workspace inteiro)
function SecurityScanner.ScanInstance(root: Instance, allowZeroScriptsOnly: boolean?): ScanReport
	local strictVisualOnly = (allowZeroScriptsOnly == nil) or (allowZeroScriptsOnly == true)
	local findings: { SecurityFinding } = {}
	local totalInstances = 0
	local scriptCount = 0

	local function checkObj(obj: Instance)
		totalInstances += 1
		if obj:IsA("LuaSourceContainer") then
			scriptCount += 1
			local fullPath = obj:GetFullName()
			if strictVisualOnly then
				table.insert(findings, {
					severity = "HIGH",
					path = fullPath,
					className = obj.ClassName,
					reason = "Script encontrado em asset puramente ambiental (Seção 26 exige revisão manual)",
				})
			end

			local ok, src = pcall(function()
				return (obj :: any).Source
			end)
			if ok and type(src) == "string" then
				for _, rule in ipairs(SUSPICIOUS_PATTERNS) do
					if string.find(src, rule.pattern) then
						table.insert(findings, {
							severity = rule.severity,
							path = fullPath,
							className = obj.ClassName,
							reason = rule.label,
						})
					end
				end
				-- Alerta para linhas excessivamente longas (ofuscação/minificação de malware)
				if #src > 8000 and not string.find(src, "\n") then
					table.insert(findings, {
						severity = "CRITICAL",
						path = fullPath,
						className = obj.ClassName,
						reason = "Código em linha única muito longa (forte indício de ofuscação)",
					})
				end
			end
		end
	end

	checkObj(root)
	for _, desc in ipairs(root:GetDescendants()) do
		checkObj(desc)
	end

	local approved = (#findings == 0)
	return {
		targetName = root:GetFullName(),
		totalInstances = totalInstances,
		scriptCount = scriptCount,
		approved = approved,
		findings = findings,
	}
end

function SecurityScanner.FormatReport(report: ScanReport): string
	local lines = {
		"=== RELATÓRIO DE SEGURANÇA (SEÇÃO 26) ===",
		string.format("Alvo: %s", report.targetName),
		string.format("Objetos inspecionados: %d | Scripts encontrados: %d", report.totalInstances, report.scriptCount),
		string.format("Status: %s", if report.approved then "APROVADO (LIMPO)" else "REJEITADO / REQUER REVISÃO"),
	}
	for _, f in ipairs(report.findings) do
		table.insert(lines, string.format("  [%s] %s (%s) — %s", f.severity, f.path, f.className, f.reason))
	end
	return table.concat(lines, "\n")
end

return SecurityScanner
