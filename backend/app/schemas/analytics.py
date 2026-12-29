from pydantic import BaseModel, Field


class UserAnalyticsResponse(BaseModel):
    totalVerifications: int = Field(0, description="Total number of verification jobs submitted")
    totalClaimsVerified: int = Field(0, description="Total number of atomic claims extracted & verified")
    supportedCount: int = Field(0, description="Count of supported claims")
    contradictedCount: int = Field(0, description="Count of contradicted claims")
    unsupportedCount: int = Field(0, description="Count of unsupported claims")
    supportedPercentage: float = Field(0.0, description="Percentage of claims verified as supported")
    contradictedPercentage: float = Field(0.0, description="Percentage of claims verified as contradicted")
    unsupportedPercentage: float = Field(0.0, description="Percentage of claims verified as unsupported")
    documentsVerified: int = Field(0, description="Total documents/PDFs verified")
    savedReportsCount: int = Field(0, description="Total saved/bookmarked verification reports")
