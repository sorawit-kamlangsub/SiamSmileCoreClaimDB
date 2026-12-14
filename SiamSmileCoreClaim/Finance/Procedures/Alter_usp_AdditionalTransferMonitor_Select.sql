USE [CoreClaim]
GO
/****** Object:  StoredProcedure [finance].[usp_AdditionalTransferMonitor_Select]    Script Date: 10/6/2026 1:38:29 PM ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
-- =============================================
-- Author:		Sorawit kamlangsub
-- Create date: 2026-09-03
/* 
   Update date: 
*/
-- Description:	Monitor AdditionalTransfer
-- =============================================
ALTER PROCEDURE [finance].[usp_AdditionalTransferMonitor_Select] 
/* Add the parameters for the stored procedure here
 comment if not receive parameter*/
	@BranchId INT = NULL
	,@PaymentStatusId INT = NULL
	,@IndexStart	INT = NULL
	,@PageSize		INT = NULL
	,@StartDate		DATETIME = NULL
	,@EndDate		DATETIME = NULL
	,@SearchTypeId	INT = NULL
	,@SortField		NVARCHAR(MAX)	= NULL
	,@OrderType		NVARCHAR(MAX)	= NULL
	,@SearchDetail	NVARCHAR(MAX)	= NULL
AS
BEGIN
/*SET NOCOUNT ON added to prevent extra result sets from interfering with SELECT statements.*/
	SET NOCOUNT ON;

/*Default Declare for Paging*/
	IF @IndexStart      IS NULL    SET @IndexStart    = 0;
	IF @PageSize        IS NULL    SET @PageSize        = 10;
	IF @SearchDetail    IS NULL    SET @SearchDetail    = ''; 
-----------------------------------

	DECLARE @DateFrom DATETIME2(7) = @StartDate
          , @DateTo   DATETIME2(7) = DATEADD(DAY, 1, CONVERT(DATETIME2(7), @EndDate));

	SELECT
	 cc.CaseId 
	 ,cl.ClaimId
	 ,cl.ClaimNo
	 ,cc.CaseNo 
	 ,cl.CreatedDate
	 ,cl.CustomerName
	 ,''						[BranchName]
	 ,pms.PaymentStatusNameTH	PaymentStatusNameTH
	 ,''						Remark
	 ,rs.TotalNetPaidAmount
	 ,pm.TotalNetPaidAmount		AddPayAmount
	 ,COUNT(cc.CaseId) OVER()   TotalCount
	 ,pm.PaymentStatusId
	 ,cpa.CasePayableId
	 ,pm.PaymentId
	FROM finance.Payment pm
	INNER JOIN finance.PaymentItem pmi
		ON pm.PaymentId = pmi.PaymentId
	INNER JOIN [process].[CasePayable] cpa
		ON pmi.CasePayableId = cpa.CasePayableId
	INNER JOIN core.[Case] cc
		ON cpa.CaseId = cc.CaseId
	INNER JOIN core.Claim cl 
		ON cc.ClaimId = cl.ClaimId
	INNER JOIN [process].CaseAdjustment ajs
		ON cpa.CaseAdjustmentId = ajs.CaseAdjustmentId
	LEFT JOIN 
	(
		SELECT 
			PaymentStatusId
			,PaymentStatusNameTH
			,IsActive
		FROM [master].PaymentStatus 
		WHERE IsActive = 1
	) pms
		ON pm.PaymentStatusId = pms.PaymentStatusId
	LEFT JOIN 
	(
		SELECT 
		 SUM(pmi.NetPaidAmount) TotalNetPaidAmount
		 ,cpa.CaseId
		FROM finance.PaymentItem pmi
		INNER JOIN finance.Payment pm
			ON pmi.PaymentId = pm.PaymentId
		INNER JOIN [process].CasePayable cpa
			ON pmi.CasePayableId = cpa.CasePayableId
		WHERE pmi.IsActive = 1
		AND cpa.IsActive = 1
		AND pm.PaymentStatusId = 3
		GROUP BY cpa.CaseId
	) rs
		ON cc.CaseId = rs.CaseId
	WHERE pm.IsActive = 1
	AND pmi.IsActive = 1
	AND cpa.IsActive = 1
	AND cc.IsActive = 1
	AND cl.IsActive = 1
	AND pm.PaymentTypeId = 4
	AND (@PaymentStatusId IS NULL OR @PaymentStatusId = 0 OR pm.PaymentStatusId = @PaymentStatusId)
	AND(@BranchId IS NULL OR @BranchId = 0 OR cl.CreatedByBranchId = @BranchId)
	AND (pm.PaymentDate >= @DateFrom AND pm.PaymentDate < @DateTo)
	AND (
		@SearchDetail = N''
		OR (LEFT(@SearchDetail,2) = N'CL' AND cl.ClaimNo = @SearchDetail)
		OR (LEFT(@SearchDetail,2) = N'CC' AND cc.CaseNo = @SearchDetail)
	)

	ORDER BY 
		CASE WHEN @OrderType IS NULL    AND @SortField IS NULL        THEN cl.CreatedDate END DESC
		--,CASE WHEN @OrderType = 'ASC'    AND @SortField ='CreatedDate'    THEN <ColumnName> END ASC
		--,CASE WHEN @OrderType = 'DESC'    AND @SortField ='CreatedDate'    THEN <ColumnName> END DESC

OFFSET @IndexStart ROWS FETCH NEXT @PageSize ROWS ONLY

END
