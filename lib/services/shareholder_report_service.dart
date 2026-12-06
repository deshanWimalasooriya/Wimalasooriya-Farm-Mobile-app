import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/equity_models.dart';

class ShareholderReportService {
  ShareholderReportService._();

  static final _navy = PdfColor.fromHex('#0B1B3D');
  static final _gold = PdfColor.fromHex('#D4AF37');
  static final _softBg = PdfColor.fromHex('#F8FAFC');
  static final _border = PdfColor.fromHex('#CBD5E1');
  static final _lkrFmt = NumberFormat('#,##0.00');
  static final _intFmt = NumberFormat('#,##0');
  static final _dateFmt = DateFormat('MMM dd, yyyy');

  /// 1. Individual Shareholder Profit & Dividend Report (Print / Save PDF)
  static Future<void> printIndividualShareholderReport({
    required ShareholderProfile holder,
    required EquityConfig config,
    required List<ShareholderMonthlyDividend> monthlyLogs,
    required List<DividendSettlement> settlements,
  }) async {
    final doc = pw.Document();
    final nowStr = DateFormat('MMM dd, yyyy • hh:mm a').format(DateTime.now());
    final ownershipPct = holder.ownershipPercentage(config.totalShares);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (ctx) => _buildHeader(
          title: 'SHAREHOLDER PROFIT & DIVIDEND STATEMENT',
          subtitle: 'Generated: $nowStr',
        ),
        footer: (ctx) => _buildFooter(ctx),
        build: (ctx) => [
          // Shareholder Identity & Equity Info
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: _softBg,
              border: pw.Border.all(color: _gold, width: 1),
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  holder.name,
                  style: pw.TextStyle(
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                    color: _navy,
                  ),
                ),
                pw.SizedBox(height: 6),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text('Email: ${holder.email}', style: const pw.TextStyle(fontSize: 10)),
                          pw.Text('NIC / Passport: ${holder.nic.isNotEmpty ? holder.nic : "-"}', style: const pw.TextStyle(fontSize: 10)),
                          pw.Text('Phone: ${holder.phone.isNotEmpty ? holder.phone : "-"}', style: const pw.TextStyle(fontSize: 10)),
                          pw.Text('Certificate No: ${holder.certificateNo.isNotEmpty ? holder.certificateNo : "-"}', style: const pw.TextStyle(fontSize: 10)),
                        ],
                      ),
                    ),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.end,
                        children: [
                          pw.Text(
                            'Shares Owned: ${_intFmt.format(holder.sharesOwned)} (${ownershipPct.toStringAsFixed(2)}%)',
                            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: _navy),
                          ),
                          pw.Text('Invested Capital: LKR ${_lkrFmt.format(holder.totalInvestedLkr)}', style: const pw.TextStyle(fontSize: 10)),
                          pw.Text(
                            'Bank: ${holder.bankName.isNotEmpty ? "${holder.bankName} (${holder.bankBranch})" : "Not Set"}',
                            style: const pw.TextStyle(fontSize: 10),
                          ),
                          pw.Text(
                            'Account: ${holder.accountNumber.isNotEmpty ? holder.accountNumber : "-"}',
                            style: const pw.TextStyle(fontSize: 10),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),

          // Summary Totals Row
          pw.Row(
            children: [
              _summaryBox('Total Profit Earned', 'LKR ${_lkrFmt.format(holder.totalDividendsEarnedLkr)}'),
              pw.SizedBox(width: 10),
              _summaryBox('Total Paid Out', 'LKR ${_lkrFmt.format(holder.totalDividendsPaidLkr)}'),
              pw.SizedBox(width: 10),
              _summaryBox(
                'Unpaid Balance',
                'LKR ${_lkrFmt.format(holder.unpaidDividendBalanceLkr)}',
                highlight: true,
              ),
            ],
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            holder.isEligibleForYearEndPayout(config.minDividendPayoutLkr)
                ? 'Year-End Payout Status: ELIGIBLE (>= LKR ${_lkrFmt.format(config.minDividendPayoutLkr)})'
                : 'Year-End Payout Status: ROLLOVER ACCUMULATING (Minimum LKR ${_lkrFmt.format(config.minDividendPayoutLkr)} required)',
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: _navy,
            ),
          ),
          pw.SizedBox(height: 16),

          // Monthly Dividend Logs Table
          pw.Text(
            'Monthly Profit & Dividend Logs',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _navy),
          ),
          pw.SizedBox(height: 6),
          if (monthlyLogs.isEmpty)
            pw.Text('No confirmed monthly dividend records yet.', style: const pw.TextStyle(fontSize: 10))
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white, fontSize: 9),
              headerDecoration: pw.BoxDecoration(color: _navy),
              cellStyle: const pw.TextStyle(fontSize: 9),
              border: pw.TableBorder.all(color: _border, width: 0.5),
              headers: ['Month', 'Confirmed Farm Profit', 'Shares Snapshot', 'Dividend (LKR)', 'Status'],
              data: monthlyLogs.map((l) => [
                l.periodLabel,
                _lkrFmt.format(l.confirmedMonthlyProfitSnapshot),
                _intFmt.format(l.sharesSnapshot),
                _lkrFmt.format(l.dividendAmountLkr),
                l.payoutStatus.toUpperCase(),
              ]).toList(),
            ),
          pw.SizedBox(height: 18),

          // Bank Settlement History
          pw.Text(
            'Bank Settlement History',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _navy),
          ),
          pw.SizedBox(height: 6),
          if (settlements.isEmpty)
            pw.Text('No bank settlements recorded yet.', style: const pw.TextStyle(fontSize: 10))
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white, fontSize: 9),
              headerDecoration: pw.BoxDecoration(color: _navy),
              cellStyle: const pw.TextStyle(fontSize: 9),
              border: pw.TableBorder.all(color: _border, width: 0.5),
              headers: ['Paid Date', 'Amount (LKR)', 'Bank Account', 'Transfer Reference', 'Months Covered'],
              data: settlements.map((s) => [
                s.paidAt != null ? _dateFmt.format(s.paidAt!) : '-',
                _lkrFmt.format(s.amountPaidLkr),
                '${s.bankName} ${s.accountNumber}'.trim(),
                s.paymentReference,
                s.includedMonthKeys.join(', '),
              ]).toList(),
            ),
        ],
      ),
    );

    await Printing.layoutPdf(
      name: 'Shareholder_Report_${holder.name.replaceAll(' ', '_')}.pdf',
      onLayout: (format) async => doc.save(),
    );
  }

  /// 2. Overall Company & Shareholders Report (Print / Save PDF)
  static Future<void> printOverallCompanyReport({
    required EquityConfig config,
    required List<ShareholderProfile> holders,
    required List<MonthlyProfitLog> profitLogs,
  }) async {
    final doc = pw.Document();
    final nowStr = DateFormat('MMM dd, yyyy • hh:mm a').format(DateTime.now());

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (ctx) => _buildHeader(
          title: 'COMPANY EQUITY & SHAREHOLDERS EXECUTIVE REPORT',
          subtitle: 'Generated: $nowStr',
        ),
        footer: (ctx) => _buildFooter(ctx),
        build: (ctx) => [
          // Valuation & Equity KPI Summary
          pw.Row(
            children: [
              _summaryBox('Company Valuation', 'LKR ${_lkrFmt.format(config.companyValuationLkr)}'),
              pw.SizedBox(width: 8),
              _summaryBox('Investor Pool (${config.investorPoolPercent.toStringAsFixed(1)}%)',
                  '${_intFmt.format(config.allocatedInvestorShares)} / ${_intFmt.format(config.investorPoolLimit)} sh'),
              pw.SizedBox(width: 8),
              _summaryBox('Share Price', 'LKR ${_lkrFmt.format(config.sharePriceLkr)}'),
            ],
          ),
          pw.SizedBox(height: 16),

          // Confirmed Monthly Profits Table
          pw.Text(
            'Confirmed Monthly Profit Logs',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _navy),
          ),
          pw.SizedBox(height: 6),
          if (profitLogs.isEmpty)
            pw.Text('No monthly profit confirmations recorded yet.', style: const pw.TextStyle(fontSize: 10))
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white, fontSize: 9),
              headerDecoration: pw.BoxDecoration(color: _navy),
              cellStyle: const pw.TextStyle(fontSize: 9),
              border: pw.TableBorder.all(color: _border, width: 0.5),
              headers: ['Month', 'System Profit (LKR)', 'Confirmed Profit (LKR)', 'Pool %', 'Investor Payout (LKR)'],
              data: profitLogs.map((m) => [
                m.periodLabel,
                _lkrFmt.format(m.systemCalculatedProfit),
                _lkrFmt.format(m.confirmedProfit),
                '${m.investorPoolPercentSnapshot.toStringAsFixed(1)}%',
                _lkrFmt.format(m.totalAllocatedInvestorPayout),
              ]).toList(),
            ),
          pw.SizedBox(height: 18),

          // Per-Shareholder Summary Table
          pw.Text(
            'Shareholder Cap Table & Year-End Payout Status',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _navy),
          ),
          pw.SizedBox(height: 6),
          if (holders.isEmpty)
            pw.Text('No registered shareholders.', style: const pw.TextStyle(fontSize: 10))
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white, fontSize: 8.5),
              headerDecoration: pw.BoxDecoration(color: _navy),
              cellStyle: const pw.TextStyle(fontSize: 8.5),
              border: pw.TableBorder.all(color: _border, width: 0.5),
              headers: ['Shareholder', 'Shares', 'Total Earned', 'Paid', 'Unpaid Balance', 'Payout Status'],
              data: holders.map((h) {
                final eligible = h.isEligibleForYearEndPayout(config.minDividendPayoutLkr);
                return [
                  h.name,
                  _intFmt.format(h.sharesOwned),
                  _lkrFmt.format(h.totalDividendsEarnedLkr),
                  _lkrFmt.format(h.totalDividendsPaidLkr),
                  _lkrFmt.format(h.unpaidDividendBalanceLkr),
                  eligible
                      ? 'Eligible (>= ${_intFmt.format(config.minDividendPayoutLkr)})'
                      : 'Accumulating',
                ];
              }).toList(),
            ),
        ],
      ),
    );

    await Printing.layoutPdf(
      name: 'Wimalasooriya_Farms_Equity_Report.pdf',
      onLayout: (format) async => doc.save(),
    );
  }

  static pw.Widget _buildHeader({required String title, required String subtitle}) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 16),
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(
        color: _navy,
        borderRadius: pw.BorderRadius.circular(8),
        border: pw.Border.all(color: _gold, width: 1.5),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'WIMALASOORIYA FARMS (PVT) LTD',
            style: pw.TextStyle(
              color: _gold,
              fontSize: 11,
              fontWeight: pw.FontWeight.bold,
              letterSpacing: 1.0,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            title,
            style: pw.TextStyle(
              color: PdfColors.white,
              fontSize: 15,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            subtitle,
            style: const pw.TextStyle(color: PdfColors.grey300, fontSize: 9),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildFooter(pw.Context ctx) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 12),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Confidential — Wimalasooriya Farms Private Equity Ledger',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
          pw.Text(
            'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
        ],
      ),
    );
  }

  static pw.Widget _summaryBox(String label, String value, {bool highlight = false}) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          color: highlight ? _navy : _softBg,
          borderRadius: pw.BorderRadius.circular(6),
          border: pw.Border.all(color: highlight ? _gold : _border),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label,
              style: pw.TextStyle(
                fontSize: 8.5,
                color: highlight ? _gold : PdfColors.grey700,
              ),
            ),
            pw.SizedBox(height: 3),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: highlight ? PdfColors.white : _navy,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
