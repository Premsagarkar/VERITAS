import csv
import io
from datetime import datetime, timezone
from typing import Any, Dict, List

from reportlab.lib import colors
from reportlab.lib.pagesizes import letter
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.pdfgen import canvas
from reportlab.platypus import (
    HRFlowable,
    KeepTogether,
    Paragraph,
    SimpleDocTemplate,
    Spacer,
    Table,
    TableStyle,
)


def sanitize_csv_cell(value: Any) -> str:
    """
    Sanitizes values against CSV/DDE formula injection.
    Prefixes values starting with '=', '+', '-', '@', '\t', '\r' with a single quote.
    """
    if value is None:
        return ""
    text = str(value)
    if text and text[0] in ("=", "+", "-", "@", "\t", "\r"):
        return f"'{text}"
    return text


class NumberedCanvas(canvas.Canvas):
    """Two-pass canvas for dynamic total page count and professional header/footer."""

    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self._saved_page_states = []

    def showPage(self):
        self._saved_page_states.append(dict(self.__dict__))
        self._startPage()

    def save(self):
        num_pages = len(self._saved_page_states)
        for state in self._saved_page_states:
            self.__dict__.update(state)
            self.draw_header_footer(num_pages)
            super().showPage()
        super().save()

    def draw_header_footer(self, total_pages: int):
        self.saveState()
        self.setFont("Helvetica", 8)
        self.setFillColor(colors.HexColor("#64748B"))

        # Footer on all pages
        page_str = f"Page {self._pageNumber} of {total_pages}"
        self.drawRightString(letter[0] - 40, 25, page_str)
        self.drawString(
            40,
            25,
            "VERITAS Verification Report • Multi-source Evidence Corroboration • Confidential",
        )

        # Header on pages 2+
        if self._pageNumber > 1:
            self.drawString(40, letter[1] - 30, "VERITAS Verification System - Report Detail")
            self.setStrokeColor(colors.HexColor("#E2E8F0"))
            self.setLineWidth(0.5)
            self.line(40, letter[1] - 34, letter[0] - 40, letter[1] - 34)

        self.restoreState()


class ReportGenerator:
    """Service to generate verification reports in PDF, JSON, and CSV formats."""

    @staticmethod
    def generate_json(
        verification: Dict[str, Any],
        claims: List[Dict[str, Any]],
        sources: List[Dict[str, Any]],
    ) -> Dict[str, Any]:
        """Generates structured, clean JSON report payload."""
        return {
            "version": "1.0",
            "exportedAt": datetime.now(timezone.utc).isoformat(),
            "verification": {
                "id": verification.get("id"),
                "title": verification.get("title"),
                "text": verification.get("text"),
                "status": verification.get("status"),
                "verdict": verification.get("verdict"),
                "confidenceScore": verification.get("confidenceScore"),
                "evidenceCoverage": verification.get("evidenceCoverage"),
                "claimCount": verification.get("claimCount", len(claims)),
                "supportedCount": verification.get("supportedCount", 0),
                "contradictedCount": verification.get("contradictedCount", 0),
                "unsupportedCount": verification.get("unsupportedCount", 0),
                "conflict": verification.get("conflict", False),
                "temporal": verification.get("temporal", False),
                "documentSummary": verification.get("documentSummary"),
                "createdAt": verification.get("createdAt"),
            },
            "claims": claims,
            "sources": sources,
        }

    @staticmethod
    def generate_csv(
        verification: Dict[str, Any],
        claims: List[Dict[str, Any]],
        sources: List[Dict[str, Any]],
    ) -> str:
        """Generates CSV report safe against spreadsheet formula injection."""
        output = io.StringIO()
        writer = csv.writer(output, quoting=csv.QUOTE_MINIMAL)

        # Header row
        headers = [
            "Claim ID",
            "Original Claim",
            "Resolved Claim",
            "Verdict",
            "Confidence",
            "Explanation",
            "Temporal Outdated Flag",
            "Source Name",
            "Source Title",
            "Source URL",
            "Source Type",
            "Published Date",
            "Evidence Stance",
            "Passage Quote",
        ]
        writer.writerow(headers)

        if not claims:
            # Output minimal summary row
            writer.writerow([
                sanitize_csv_cell("N/A"),
                sanitize_csv_cell(verification.get("text", "")),
                sanitize_csv_cell(verification.get("text", "")),
                sanitize_csv_cell(verification.get("verdict", "UNSUPPORTED")),
                sanitize_csv_cell(f"{((verification.get('confidenceScore') or 0.0) * 100):.1f}%"),
                sanitize_csv_cell("No individual claims extracted."),
                sanitize_csv_cell("False"),
                sanitize_csv_cell(""),
                sanitize_csv_cell(""),
                sanitize_csv_cell(""),
                sanitize_csv_cell(""),
                sanitize_csv_cell(""),
                sanitize_csv_cell(""),
                sanitize_csv_cell(""),
            ])
            return output.getvalue()

        for claim in claims:
            c_id = sanitize_csv_cell(claim.get("id", ""))
            orig_claim = sanitize_csv_cell(claim.get("originalClaim", ""))
            res_claim = sanitize_csv_cell(claim.get("resolvedClaim", orig_claim))
            verdict = sanitize_csv_cell(claim.get("verdict", "UNSUPPORTED"))
            conf_score = claim.get("confidenceScore", 0.0)
            confidence = sanitize_csv_cell(f"{(conf_score * 100):.1f}%")
            explanation = sanitize_csv_cell(claim.get("explanation", ""))
            temporal_flag = sanitize_csv_cell(
                claim.get("temporal", {}).get("outdatedFlag", False)
                if isinstance(claim.get("temporal"), dict)
                else False
            )

            supp_passages = claim.get("supportingPassages", [])
            contra_passages = claim.get("contradictingPassages", [])

            if not supp_passages and not contra_passages:
                writer.writerow([
                    c_id,
                    orig_claim,
                    res_claim,
                    verdict,
                    confidence,
                    explanation,
                    temporal_flag,
                    sanitize_csv_cell(""),
                    sanitize_csv_cell(""),
                    sanitize_csv_cell(""),
                    sanitize_csv_cell(""),
                    sanitize_csv_cell(""),
                    sanitize_csv_cell("NONE"),
                    sanitize_csv_cell("No direct corroborating passages found."),
                ])
                continue

            for p in supp_passages:
                writer.writerow([
                    c_id,
                    orig_claim,
                    res_claim,
                    verdict,
                    confidence,
                    explanation,
                    temporal_flag,
                    sanitize_csv_cell(p.get("sourceName", "")),
                    sanitize_csv_cell(p.get("title", "")),
                    sanitize_csv_cell(p.get("url", "")),
                    sanitize_csv_cell(p.get("sourceType", "")),
                    sanitize_csv_cell(p.get("publishedDate", "")),
                    sanitize_csv_cell("SUPPORTS"),
                    sanitize_csv_cell(p.get("quote", "")),
                ])

            for p in contra_passages:
                writer.writerow([
                    c_id,
                    orig_claim,
                    res_claim,
                    verdict,
                    confidence,
                    explanation,
                    temporal_flag,
                    sanitize_csv_cell(p.get("sourceName", "")),
                    sanitize_csv_cell(p.get("title", "")),
                    sanitize_csv_cell(p.get("url", "")),
                    sanitize_csv_cell(p.get("sourceType", "")),
                    sanitize_csv_cell(p.get("publishedDate", "")),
                    sanitize_csv_cell("CONTRADICTS"),
                    sanitize_csv_cell(p.get("quote", "")),
                ])

        return output.getvalue()

    @staticmethod
    def generate_pdf(
        verification: Dict[str, Any],
        claims: List[Dict[str, Any]],
        sources: List[Dict[str, Any]],
    ) -> bytes:
        """Generates a multi-page verification report PDF."""
        buffer = io.BytesIO()
        doc = SimpleDocTemplate(
            buffer,
            pagesize=letter,
            leftMargin=36,
            rightMargin=36,
            topMargin=40,
            bottomMargin=40,
        )

        styles = getSampleStyleSheet()
        title_style = ParagraphStyle(
            "DocTitle",
            parent=styles["Heading1"],
            fontSize=18,
            leading=22,
            textColor=colors.HexColor("#0F172A"),
            fontName="Helvetica-Bold",
        )
        subtitle_style = ParagraphStyle(
            "DocSubtitle",
            parent=styles["Normal"],
            fontSize=9,
            leading=12,
            textColor=colors.HexColor("#64748B"),
            fontName="Helvetica",
        )
        heading2_style = ParagraphStyle(
            "Heading2Custom",
            parent=styles["Heading2"],
            fontSize=12,
            leading=16,
            textColor=colors.HexColor("#0D9488"),
            fontName="Helvetica-Bold",
        )
        body_style = ParagraphStyle(
            "BodyCustom",
            parent=styles["Normal"],
            fontSize=9,
            leading=13,
            textColor=colors.HexColor("#1E293B"),
            fontName="Helvetica",
        )
        quote_style = ParagraphStyle(
            "QuoteCustom",
            parent=styles["Normal"],
            fontSize=8.5,
            leading=12,
            textColor=colors.HexColor("#334155"),
            fontName="Helvetica-Oblique",
        )
        badge_style = ParagraphStyle(
            "BadgeText",
            parent=styles["Normal"],
            fontSize=8.5,
            leading=10,
            fontName="Helvetica-Bold",
            alignment=1,
        )

        elements = []

        # 1. Header Banner Table
        v_id = verification.get("id", "N/A")
        created_at = verification.get("createdAt", datetime.now(timezone.utc).isoformat())
        header_table_data = [
            [
                Paragraph("<b>VERITAS</b> VERIFICATION REPORT", title_style),
                Paragraph(f"<b>ID:</b> {v_id[:16]}...<br/><b>Date:</b> {created_at[:10]}", subtitle_style),
            ]
        ]
        header_table = Table(header_table_data, colWidths=[360, 180])
        header_table.setStyle(
            TableStyle([
                ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
                ("ALIGN", (1, 0), (1, 0), "RIGHT"),
            ])
        )
        elements.append(header_table)
        elements.append(Spacer(1, 10))
        elements.append(HRFlowable(width="100%", thickness=1, color=colors.HexColor("#0D9488"), spaceAfter=12))

        # 2. Executive Summary Metrics Table
        verdict = (verification.get("verdict") or "UNSUPPORTED").upper()
        conf_pct = f"{((verification.get('confidenceScore') or 0.0) * 100):.1f}%"
        coverage_pct = f"{(verification.get('evidenceCoverage') or 0.0):.1f}%"

        supp_count = verification.get("supportedCount", 0)
        contra_count = verification.get("contradictedCount", 0)
        unsupp_count = verification.get("unsupportedCount", 0)
        total_claims = verification.get("claimCount", len(claims))

        verdict_color = colors.HexColor("#10B981") if verdict == "SUPPORTED" else (
            colors.HexColor("#EF4444") if verdict == "CONTRADICTED" else colors.HexColor("#F59E0B")
        )

        metrics_data = [
            [
                Paragraph(f"<b>Overall Verdict</b><br/><font color='{verdict_color.hexval()}'><b>{verdict}</b></font>", body_style),
                Paragraph(f"<b>Confidence</b><br/><b>{conf_pct}</b>", body_style),
                Paragraph(f"<b>Coverage</b><br/><b>{coverage_pct}</b>", body_style),
                Paragraph(f"<b>Claims ({total_claims})</b><br/><font color='#10B981'>{supp_count} S</font> • <font color='#EF4444'>{contra_count} C</font> • <font color='#F59E0B'>{unsupp_count} U</font>", body_style),
            ]
        ]
        metrics_table = Table(metrics_data, colWidths=[135, 135, 135, 135])
        metrics_table.setStyle(
            TableStyle([
                ("BACKGROUND", (0, 0), (-1, -1), colors.HexColor("#F8FAFC")),
                ("BOX", (0, 0), (-1, -1), 1, colors.HexColor("#CBD5E1")),
                ("INNERGRID", (0, 0), (-1, -1), 0.5, colors.HexColor("#E2E8F0")),
                ("TOPPADDING", (0, 0), (-1, -1), 8),
                ("BOTTOMPADDING", (0, 0), (-1, -1), 8),
                ("LEFTPADDING", (0, 0), (-1, -1), 8),
                ("RIGHTPADDING", (0, 0), (-1, -1), 8),
            ])
        )
        elements.append(metrics_table)
        elements.append(Spacer(1, 14))

        # 3. Analyzed AI Response
        elements.append(Paragraph("ORIGINAL ANALYZED RESPONSE", heading2_style))
        elements.append(Spacer(1, 4))
        orig_text = verification.get("text", "")
        text_box_data = [[Paragraph(orig_text, body_style)]]
        text_box = Table(text_box_data, colWidths=[540])
        text_box.setStyle(
            TableStyle([
                ("BACKGROUND", (0, 0), (-1, -1), colors.HexColor("#F1F5F9")),
                ("BOX", (0, 0), (-1, -1), 0.5, colors.HexColor("#CBD5E1")),
                ("TOPPADDING", (0, 0), (-1, -1), 8),
                ("BOTTOMPADDING", (0, 0), (-1, -1), 8),
                ("LEFTPADDING", (0, 0), (-1, -1), 8),
                ("RIGHTPADDING", (0, 0), (-1, -1), 8),
            ])
        )
        elements.append(text_box)
        elements.append(Spacer(1, 16))

        # 4. Conflict / Temporal Global Banner (if applicable)
        if verification.get("conflict"):
            conflict_banner = Table(
                [[Paragraph("<b>EVIDENCE CONFLICT DETECTED:</b> Contradictory evidence was identified across independent sources.", quote_style)]],
                colWidths=[540],
            )
            conflict_banner.setStyle(
                TableStyle([
                    ("BACKGROUND", (0, 0), (-1, -1), colors.HexColor("#FEF3C7")),
                    ("BOX", (0, 0), (-1, -1), 1, colors.HexColor("#F59E0B")),
                    ("TOPPADDING", (0, 0), (-1, -1), 6),
                    ("BOTTOMPADDING", (0, 0), (-1, -1), 6),
                ])
            )
            elements.append(conflict_banner)
            elements.append(Spacer(1, 12))

        # 5. Claims & Evidence Breakdown
        elements.append(Paragraph("ATOMIC CLAIMS & CORROBORATION BREAKDOWN", heading2_style))
        elements.append(Spacer(1, 6))

        for idx, claim in enumerate(claims, start=1):
            c_id = claim.get("id", f"CLM-{idx:03d}")
            c_verdict = (claim.get("verdict") or "UNSUPPORTED").upper()
            c_conf = f"{((claim.get('confidenceScore') or 0.0) * 100):.1f}%"
            resolved_text = claim.get("resolvedClaim") or claim.get("originalClaim", "")
            explanation = claim.get("explanation") or "Synthesized evaluation based on retrieved evidence."

            v_badge_color = "#10B981" if c_verdict == "SUPPORTED" else (
                "#EF4444" if c_verdict == "CONTRADICTED" else "#F59E0B"
            )

            claim_header = [
                Paragraph(f"<b>{c_id}: {resolved_text}</b>", body_style),
                Paragraph(f"<font color='{v_badge_color}'><b>{c_verdict} ({c_conf})</b></font>", badge_style),
            ]
            claim_table = Table([claim_header], colWidths=[420, 120])
            claim_table.setStyle(
                TableStyle([
                    ("BACKGROUND", (0, 0), (-1, -1), colors.HexColor("#F8FAFC")),
                    ("BOTTOMPADDING", (0, 0), (-1, -1), 4),
                    ("TOPPADDING", (0, 0), (-1, -1), 4),
                    ("LINEBELOW", (0, 0), (-1, -1), 0.5, colors.HexColor("#CBD5E1")),
                ])
            )

            claim_flowables = [claim_table, Spacer(1, 4)]
            claim_flowables.append(Paragraph(f"<b>Verdict Rationale:</b> {explanation}", body_style))

            # Temporal / Conflict on claim
            temporal = claim.get("temporal")
            if isinstance(temporal, dict) and temporal.get("outdatedFlag"):
                claim_flowables.append(
                    Paragraph("<font color='#D97706'><b>Temporal Note:</b> This claim represents an outdated/historic assertion.</font>", quote_style)
                )

            # Supporting Excerpts
            supp_passages = claim.get("supportingPassages", [])
            if supp_passages:
                claim_flowables.append(Spacer(1, 4))
                claim_flowables.append(Paragraph("<b>Supporting Evidence:</b>", body_style))
                for p in supp_passages:
                    src_name = p.get("sourceName", "Source")
                    title = p.get("title", "")
                    p_url = p.get("url", "")
                    quote = p.get("quote", "")
                    claim_flowables.append(
                        Paragraph(f"• <b>{src_name}</b> ({title}) — <i>\"{quote}\"</i><br/><font color='#0D9488'>{p_url}</font>", quote_style)
                    )

            # Contradicting Excerpts
            contra_passages = claim.get("contradictingPassages", [])
            if contra_passages:
                claim_flowables.append(Spacer(1, 4))
                claim_flowables.append(Paragraph("<b>Contradicting Evidence:</b>", body_style))
                for p in contra_passages:
                    src_name = p.get("sourceName", "Source")
                    title = p.get("title", "")
                    p_url = p.get("url", "")
                    quote = p.get("quote", "")
                    claim_flowables.append(
                        Paragraph(f"• <b>{src_name}</b> ({title}) — <i>\"{quote}\"</i><br/><font color='#0D9488'>{p_url}</font>", quote_style)
                    )

            claim_flowables.append(Spacer(1, 10))
            elements.append(KeepTogether(claim_flowables))

        # 6. Build PDF document using NumberedCanvas
        doc.build(elements, canvasmaker=NumberedCanvas)
        buffer.seek(0)
        return buffer.getvalue()
